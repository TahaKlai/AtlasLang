"""Local transport. Only static allowlisted resources and two engine modes."""
import json
import os
from pathlib import Path
import resource
import signal
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import BoundedSemaphore

ROOT = Path(__file__).resolve().parent
HOST = '127.0.0.1:50921'
ORIGIN = 'http://' + HOST
PID = ROOT / '.atlas.pid'
ENGINE = ROOT / 'atlas'
if not ENGINE.is_file():
    ENGINE = ROOT / '_build/default/atlas.exe'
ASSETS = {'/': ('index.html', 'text/html'), '/app.js': ('app.js', 'text/javascript'),
          '/app.css': ('app.css', 'text/css')}


class Handler(BaseHTTPRequestHandler):
    server_version = 'Atlas'
    def handle(self):
        try:
            super().handle()
        except ConnectionError:
            pass  # Editing cancels in-flight browser requests.

    def setup(self):
        super().setup()
        self.connection.settimeout(4)

    def allowed(self):
        return (self.headers.get_all('Host') == [HOST]
                and self.headers.get_all('Origin', [ORIGIN]) == [ORIGIN]
                and self.headers.get('Sec-Fetch-Site', 'none') in ('none', 'same-origin'))

    def send(self, data, mime='application/json', status=200):
        self.send_response(status)
        self.send_header('Content-Type', mime + '; charset=utf-8')
        self.send_header('Content-Length', str(len(data)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy', "default-src 'self'; img-src 'self' data:; frame-ancestors 'none'; base-uri 'none'")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if not self.allowed():
            return self.send_error(403)
        if self.path == '/examples':
            return self.send(json.dumps({p.stem: p.read_text() for p in
                                         (ROOT / 'examples').glob('*.atlas')}).encode())
        if self.path not in ASSETS:
            return self.send_error(404)
        name, mime = ASSETS[self.path]
        self.send((ROOT / 'web' / name).read_bytes(), mime)

    def do_POST(self):
        if (not self.allowed() or self.headers.get_all('Origin') != [ORIGIN]
                or self.path not in ('/inspect', '/debug')):
            return self.send_error(403)
        lengths = self.headers.get_all('Content-Length', [])
        if (len(lengths) != 1 or not lengths[0].isdigit() or len(lengths[0]) > 4
                or int(lengths[0]) > 8192 or 'Transfer-Encoding' in self.headers):
            return self.send_error(413)
        data = self.rfile.read(int(lengths[0]))
        if len(data) != int(lengths[0]) or any(c not in (9, 10, 13) and not 32 <= c <= 126 for c in data):
            return self.send(b'{"error":"Use printable ASCII, tabs and newlines."}')
        try:
            result = subprocess.run([ENGINE, self.path[1:]], input=data, stdout=subprocess.PIPE,
                                    stderr=subprocess.DEVNULL, timeout=3, check=True)
            self.send(result.stdout)
        except subprocess.SubprocessError:
            self.send(b'{"error":"Engine limit reached. Simplify the program."}')


class LocalServer(ThreadingHTTPServer):
    slots = BoundedSemaphore(6)

    def process_request(self, request, address):
        if self.slots.acquire(False):
            super().process_request(request, address)
        else:
            self.shutdown_request(request)

    def process_request_thread(self, *args):
        try:
            super().process_request_thread(*args)
        finally:
            self.slots.release()


if __name__ == '__main__':
    if sys.argv[1:] in (['stop'], ['status']):
        checking = sys.argv[1] == 'status'
        if not PID.exists():
            if not checking:
                print('AtlasLang is already stopped in this folder.')
            sys.exit(1 if checking else 0)
        pid, stamp = PID.read_text().split()
        try:
            handle = os.pidfd_open(int(pid))
            proc = Path('/proc') / pid
            if ((proc / 'stat').read_text().split()[21] != stamp or
                    (proc / 'cmdline').read_bytes().split(b'\0')[1:] != [bytes(ROOT / 'server.py'), b'']):
                sys.exit('Process identity changed. Refusing to stop.')
            if checking:
                sys.exit(0)
            signal.pidfd_send_signal(handle, signal.SIGTERM)
        except (FileNotFoundError, ProcessLookupError):
            sys.exit('Recorded process no longer running.')
        sys.exit()
    if not os.access(ENGINE, os.X_OK):
        sys.exit('Build with dune build first.')
    resource.setrlimit(resource.RLIMIT_AS, (256 << 20, 256 << 20))
    try:
        server = LocalServer(('127.0.0.1', 50921), Handler)
    except OSError as exc:
        sys.exit(f'Cannot bind {HOST}. Check port ownership. {exc}')
    PID.write_text(f"{os.getpid()} {Path('/proc/self/stat').read_text().split()[21]}")
    signal.signal(signal.SIGTERM, lambda *_: sys.exit())
    print(ORIGIN, flush=True)
    try:
        server.serve_forever()
    finally:
        PID.unlink(missing_ok=True)
