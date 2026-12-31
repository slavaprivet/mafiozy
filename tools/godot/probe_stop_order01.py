"""Matched real local-inference diagnostic; never executes game actions."""
import copy
import json
from pathlib import Path
import time
import urllib.request

base = Path(__file__).resolve().parents[2] / 'docs/ai/LIVING_NPC01_20261229'
out = base / 'STOP_ORDER_MATCHED01.json'
assert not out.exists()
original = json.loads((base / 'interactions_gui02/INTERACTIONS.json').read_text(encoding='utf-8'))['rows'][-1]['payload']
rows = []
for order in [('reply', 'tone', 'action'), ('action', 'tone', 'reply')] * 2:
    payload = copy.deepcopy(original)
    schema = payload['response_format']['json_schema']['schema']
    schema['properties'] = {key: schema['properties'][key] for key in order}
    schema['required'] = list(order)
    # Godot's diagnostic JSON serializes numeric Variants as floats on reload;
    # schema lengths on the actual original wire were integer values.
    for key in ('minLength', 'maxLength'):
        schema['properties']['reply'][key] = int(schema['properties']['reply'][key])
    payload['max_tokens'] = int(payload['max_tokens'])
    wire = json.dumps(payload, ensure_ascii=False, separators=(',', ':'))
    started = time.monotonic()
    raw, visible_ms, first_ms, last = '', None, None, {}
    request = urllib.request.Request('http://127.0.0.1:8086/v1/chat/completions', data=wire.encode(), headers={'Content-Type': 'application/json'})
    with urllib.request.urlopen(request, timeout=100) as response:
        for line in response:
            if not line.startswith(b'data: '): continue
            data = line[6:].strip()
            if data == b'[DONE]': break
            last = json.loads(data)
            content = (last.get('choices') or [{}])[0].get('delta', {}).get('content', '') or ''
            if content and first_ms is None: first_ms = round((time.monotonic()-started)*1000)
            raw += content
    rows.append({'order': order, 'wire_payload': wire, 'raw': raw, 'parsed': json.loads(raw), 'first_raw_ms': first_ms, 'elapsed_ms': round((time.monotonic()-started)*1000), 'last_event': last})
    out.write_text(json.dumps({'scope': 'Exact failed GUI history and current state. Only schema property/required order changes. Real local4B, no game effects. Four samples do not establish reliability.', 'rows': rows}, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({k: rows[-1][k] for k in ('order', 'raw', 'elapsed_ms')}, ensure_ascii=False), flush=True)
