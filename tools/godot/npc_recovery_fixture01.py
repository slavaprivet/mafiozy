"""Expendable loopback health fixture, never a language-model emulator."""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import threading

parser = argparse.ArgumentParser()
parser.add_argument('--mode', choices=['healthy', 'unhealthy'], required=True)
parser.add_argument('--ready', required=True)
parser.add_argument('--fake-model', required=True)
parser.add_argument('-ngl')
parser.add_argument('-t')
args = parser.parse_args()


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        code = 200 if args.mode == 'healthy' else 503
        if self.path != '/health':
            code = 404
        body = json.dumps({'status': 'ok' if code == 200 else 'loading'}).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
Path(args.ready).write_text(json.dumps({'port': server.server_port}), encoding='utf-8')
timer = threading.Timer(90, server.shutdown)
timer.daemon = True
timer.start()
server.serve_forever()
server.server_close()
