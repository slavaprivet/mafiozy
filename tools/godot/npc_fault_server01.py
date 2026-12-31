"""Controlled faults/UTF-8 protocol fixtures, NOT a language model or NPC."""
import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import time


class FaultHandler(BaseHTTPRequestHandler):
    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        mode = request['messages'][-1]['content']
        print('FAULT_REQUEST', mode, int(time.time() * 1000), flush=True)
        if mode.startswith('stream_'):
            self.stream_fixture(mode)
            return
        status = 200
        if mode == 'badjson':
            data = b'{'
        elif mode == 'nochoices':
            data = b'{}'
        elif mode == 'wrongtype':
            data = b'{"choices":[{"message":{"content":7}}]}'
        elif mode == 'empty':
            data = b'{"choices":[{"message":{"content":"   "}}]}'
        elif mode == 'oversize':
            data = b'x' * 70000
        elif mode == 'buffered_utf8':
            data = json.dumps({'model': 'protocol-fixture', 'choices': [
                {'message': {'content': 'Проверка UTF-8'}, 'finish_reason': 'stop'}]},
                ensure_ascii=False).encode('utf-8')
        elif mode in ('slow', 'cancel'):
            time.sleep(8)
            status, data = 503, b'controlled late failure'
        else:
            status, data = 503, b'Fault server only; this is not an LLM.'
        try:
            self.send_response(status)
            self.send_header('Content-Type', 'application/json')
            self.send_header('Content-Length', str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            pass

    def log_message(self, *_):
        pass

    def stream_fixture(self, mode):
        try:
            if mode == 'stream_badjson':
                self.send_response(200)
                self.send_header('Content-Type', 'text/event-stream')
                self.send_header('Content-Length', str(len(b'data: {\n\n')))
                self.end_headers()
                self.wfile.write(b'data: {\n\n')
                return
            data = {'model': 'protocol-fixture', 'choices': [
                {'delta': {'content': 'Проверка UTF-8'}, 'finish_reason': None}]}
            payload = ('data: ' + json.dumps(data, ensure_ascii=False) + '\n\n').encode('utf-8')
            end = {'model': 'protocol-fixture', 'choices': [
                {'delta': {}, 'finish_reason': 'stop'}]}
            ending = ('data: ' + json.dumps(end) + '\n\ndata: [DONE]\n\n').encode()
            self.send_response(200)
            self.send_header('Content-Type', 'text/event-stream')
            self.send_header('Content-Length', str(len(payload) + len(ending)))
            self.end_headers()
            split = payload.index('П'.encode('utf-8')) + 1
            self.wfile.write(payload[:split])
            self.wfile.flush()
            time.sleep(.08)
            self.wfile.write(payload[split:])
            self.wfile.flush()
            if mode == 'stream_abort':
                return
            self.wfile.write(ending)
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            pass


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--seconds', type=int, default=300)
    parser.add_argument('--port', type=int, default=8086)
    args = parser.parse_args()
    if not 1024 <= args.port <= 65535:
        parser.error('port must be between1024 and65535')
    server = ThreadingHTTPServer(('127.0.0.1', args.port), FaultHandler)
    server.timeout = 1
    print(f'FAULT_SERVER_READY localhost:{args.port}, no model responses', flush=True)
    deadline = time.monotonic() + min(300, max(10, args.seconds))
    while time.monotonic() < deadline:
        server.handle_request()
    server.server_close()
    print('FAULT_SERVER_FINISHED', flush=True)
