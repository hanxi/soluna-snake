from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from io import BytesIO
from zipfile import ZipFile

root = Path(__file__).resolve().parent

class Preview(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(root / 'web'), **kwargs)

    def end_headers(self):
        self.send_header('Cross-Origin-Opener-Policy', 'same-origin')
        self.send_header('Cross-Origin-Embedder-Policy', 'require-corp')
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def send_head(self):
        if self.path != '/main.zip':
            return super().send_head()
        data = BytesIO()
        with ZipFile(data, 'w') as archive:
            for path in ['main.game', 'main.lua', 'game.lua', *root.glob('art/*.png')]:
                archive.write(root / path, (root / path).relative_to(root))
        self.send_response(200)
        self.send_header('Content-Type', 'application/zip')
        self.send_header('Content-Length', str(data.tell()))
        self.end_headers()
        data.seek(0)
        return data

ThreadingHTTPServer(('0.0.0.0', 2089), Preview).serve_forever()
