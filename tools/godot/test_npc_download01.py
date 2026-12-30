"""Local download protocol faults, not LLM output or NPC acceptance."""
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import socket
import threading
from datetime import datetime, timezone

from install_npc_model01 import download_verified

PAYLOAD = bytes(range(251)) * 2048
DIGEST = hashlib.sha256(PAYLOAD).hexdigest()
REQUESTS = []


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        range_header = self.headers.get('Range', '')
        prior = sum(row['path'] == self.path for row in REQUESTS)
        REQUESTS.append({'path': self.path, 'range': range_header})
        offset = int(range_header.removeprefix('bytes=').split('-')[0]) if range_header else 0
        data = (b'X' + PAYLOAD[1:]) if self.path == '/bad-hash' else PAYLOAD
        partial_response = bool(range_header) and self.path != '/ignore-range'
        self.send_response(206 if partial_response else 200)
        if partial_response:
            claimed_offset = offset + 1 if self.path == '/bad-range' else offset
            self.send_header('Content-Range', f'bytes {claimed_offset}-{len(data)-1}/{len(data)}')
        else:
            offset = 0
        self.send_header('Content-Length', str(len(data) - offset))
        self.end_headers()
        try:
            if self.path == '/truncate' and prior == 0:
                self.wfile.write(data[:len(data)//2])
                self.wfile.flush()
                self.connection.shutdown(socket.SHUT_RDWR)
                self.close_connection = True
            else:
                self.wfile.write(data[offset:])
        except (BrokenPipeError, ConnectionResetError):
            pass


def main():
    stamp = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%f')
    out = Path(__file__).resolve().parents[2] / 'docs/ai/LIVING_NPC01_20261229' / ('download_fault_' + stamp)
    out.mkdir()
    server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    endpoint = f'http://127.0.0.1:{server.server_address[1]}'
    checks = []
    try:
        target = out / 'resumed.bin'
        download_verified(target, endpoint + '/truncate', len(PAYLOAD), DIGEST)
        requests = [r for r in REQUESTS if r['path'] == '/truncate']
        checks.append({'case': 'truncated_transfer_resumes_exact_bytes',
                       'passed': target.read_bytes() == PAYLOAD and len(requests) == 2
                       and requests[1]['range'] == f'bytes={len(PAYLOAD)//2}-', 'requests': requests})
        for route in ['ignore-range', 'bad-range']:
            target = out / (route + '.bin')
            partial = target.with_suffix('.bin.partial')
            partial.write_bytes(PAYLOAD[:64])
            failure = ''
            try:
                download_verified(target, endpoint + '/' + route, len(PAYLOAD), DIGEST)
            except RuntimeError as error:
                failure = str(error)
            checks.append({'case': route + '_preserves_existing_partial',
                           'passed': 'range' in failure and not target.exists()
                           and partial.read_bytes() == PAYLOAD[:64], 'failure': failure})
        target = out / 'bad-hash.bin'
        failure = ''
        try:
            download_verified(target, endpoint + '/bad-hash', len(PAYLOAD), DIGEST)
        except RuntimeError as error:
            failure = str(error)
        checks.append({'case': 'bad_hash_never_promoted', 'passed': 'SHA256' in failure
                       and not target.exists() and target.with_suffix('.bin.partial').is_file(),
                       'failure': failure})
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=5)
    result = {'scope': __doc__, 'checks': checks, 'requests': REQUESTS,
              'expected_fixture_sha256': DIGEST, 'passed': all(c['passed'] for c in checks)}
    (out / 'REPORT.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'report': str(out / 'REPORT.json'), 'passed': result['passed'], 'checks': len(checks)}))
    raise SystemExit(0 if result['passed'] else 1)


if __name__ == '__main__':
    main()
