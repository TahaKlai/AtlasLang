# AtlasLang v0.1.0

First teaching release for Ubuntu 24.04 x86-64, including Ubuntu on WSL2.
Includes the native OCaml CLI, local playground, examples and language guide.
Requires Python 3.12 for the browser server. No compiler needed.

Download the archive and SHA256SUMS into one directory. In Ubuntu run

~~~sh
sha256sum -c SHA256SUMS
tar xzf atlaslang-0.1.0-linux-x86_64.tar.gz
cd atlaslang-0.1.0-linux-x86_64
./atlas run examples/fib.atlas
bash start.sh
~~~

Expect 55. Open http://127.0.0.1:50921/ and select Run.
Use Ctrl+C or run bash stop.sh from another terminal in that directory.
Use a writable location. Windows users with Ubuntu as their default WSL
distribution can run the PowerShell wrappers from an extracted Windows folder.

Limits include 8192 ASCII source bytes, 16 KiB output, 128 nested calls,
100000 expression operations and a 512-step replay prefix. Longer successful
runs show final output at the end of the prefix. Execution precedes playback.
The server is designed for a single local learner. Avoid public exposure.
No closures, mutation, files, standard library or native Windows build.

Source and learning materials at https://github.com/TahaKlai/AtlasLang
