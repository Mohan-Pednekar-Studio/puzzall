from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit
root=Path('site').resolve()
headers=[line.strip().split(':',1) for line in (root/'_headers').read_text().splitlines() if line.startswith('  ')]
class Server(SimpleHTTPRequestHandler):
    def do_GET(self):
        if urlsplit(self.path).path=="/":
            assert (root/"_redirects").read_text()=="/ /web/ 302\n"
            self.send_response(302);self.send_header("Location","/web/");self.end_headers();return
        super().do_GET()
    def end_headers(self):
        if urlsplit(self.path).path.startswith('/web/'):
            for key,value in headers:self.send_header(key,value.strip())
        super().end_headers()
    def __init__(self,*args,**kwargs):super().__init__(*args,directory=str(root),**kwargs)
ThreadingHTTPServer(('127.0.0.1',4183),Server).serve_forever()
