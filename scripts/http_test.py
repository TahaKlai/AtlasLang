import http.client
import json

host = '127.0.0.1:50921'
origin = 'http://' + host


def post(body, status, site=origin, target=host):
    c = http.client.HTTPConnection(host, timeout=5)
    c.request('POST', '/debug', body, {'Host': target, 'Origin': site})
    r = c.getresponse()
    assert r.status == status, r.status
    assert 'Access-Control-Allow-Origin' not in r.headers
    return r.read()


post('print(1);', 403, site='https://invalid.example')
post('', 403, target='example.com')
post(' ' * 8193, 413)
assert json.loads(post('print(1/0);', 200))['error'].startswith('division')
assert json.loads(post('print(3*7);', 200))['run']['output'] == '21\n'
