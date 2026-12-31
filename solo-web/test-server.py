from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
root=Path('site').resolve()
headers={}
for line in (root/'_headers').read_text().splitlines():
    if line.startswith('  '):
        key,value=line.strip().split(':',1)
        headers[scope].append((key,value.strip()))
    elif line:
        scope=line
        headers[scope]=[]
class Server(SimpleHTTPRequestHandler):
    def end_headers(self):
        path=urlsplit(self.path).path
        for key,value in headers.get('/play/*' if path.startswith('/play/') else path,[]):self.send_header(key,value)
        super().end_headers()
    def __init__(self,*args,**kwargs):super().__init__(*args,directory=str(root),**kwargs)
ThreadingHTTPServer(('127.0.0.1',4183),Server).serve_forever()
