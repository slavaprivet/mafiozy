"""Real local streaming A/B. No engine starts, game effects or replacement speech."""
import copy
import argparse
import json
from pathlib import Path
import re
import time
import urllib.request

base = Path(__file__).resolve().parents[2] / 'docs/ai/LIVING_NPC01_20261229'
parser = argparse.ArgumentParser()
parser.add_argument('--output', default='SPEECH_FIRST_MATCHED01.json')
parser.add_argument('--repeat-stop', action='store_true')
args = parser.parse_args()
out = base / args.output
assert not out.exists()
source = json.loads((base / 'interactions_gui05/INTERACTIONS.json').read_text(encoding='utf-8'))
cases = [(0, ['action_first', 'speech_first']), (2, ['speech_first', 'action_first']),
         (3, ['action_first', 'speech_first', 'speech_first', 'action_first'])]
if args.repeat_stop:
    # Frozen diagnostic, explicitly derived from the recorded accepted stop.
    previous = source['rows'][3]
    payload = json.loads(previous['wire_payload'])
    current = json.loads(payload['messages'][-1]['content'])
    payload['messages'][-1]['content'] = previous['text']
    payload['messages'].append({'role': 'assistant', 'content': json.loads(previous['raw_envelope'])['reply']})
    current['сведения']['договорённость о движении'] = 'hold'
    current['сведения']['состояние'] = 'остаётся на месте'
    payload['messages'].append({'role': 'user', 'content': json.dumps(current, ensure_ascii=False, separators=(',', ':'))})
    source['rows'].append({'wire_payload': json.dumps(payload, ensure_ascii=False)})
    repeated = len(source['rows']) - 1
    cases = [(3, ['speech_first', 'action_first']), (repeated, ['action_first', 'speech_first', 'speech_first', 'action_first'])]
rows = []

def post(payload):
    wire = json.dumps(payload, ensure_ascii=False, separators=(',', ':'))
    req = urllib.request.Request('http://127.0.0.1:8086/v1/chat/completions',
        data=wire.encode(), headers={'Content-Type': 'application/json'})
    return urllib.request.urlopen(req, timeout=90), wire

for index, order in cases:
    original = source['rows'][index]
    for profile in order:
        payload = json.loads(original['wire_payload'])
        schema = payload['response_format']['json_schema']['schema']
        keys = ['reply', 'tone', 'action'] if profile == 'speech_first' else ['action', 'tone', 'reply']
        schema['properties'] = {key: schema['properties'][key] for key in keys}
        schema['required'] = keys
        warm = copy.deepcopy(payload)
        warm['max_tokens'], warm['stream'] = 1, False
        warm.pop('stream_options', None)
        start = time.monotonic()
        with post(warm)[0] as response:
            preparation = json.load(response)
        warm_ms = round((time.monotonic() - start) * 1000)
        start = time.monotonic()
        raw, first_ms, speech_ms, usage, finish = '', None, None, {}, ''
        response, wire = post(payload)
        with response:
            for line in response:
                if not line.startswith(b'data: '): continue
                data = line[6:].strip()
                if data == b'[DONE]': break
                event = json.loads(data)
                if event.get('usage'): usage = event['usage']
                for choice in event.get('choices', []):
                    text = choice.get('delta', {}).get('content') or ''
                    if text and first_ms is None: first_ms = round((time.monotonic()-start)*1000)
                    raw += text
                    match = re.search(r'"reply"\s*:\s*"', raw)
                    if speech_ms is None and match and len(raw) > match.end():
                        speech_ms = round((time.monotonic()-start)*1000)
                    if choice.get('finish_reason'): finish = choice['finish_reason']
        plan = json.loads(raw)
        expected = 'none' if index == 0 else ('follow' if index == 2 else 'stop')
        rows.append({'source': 'interactions_gui05/INTERACTIONS.json', 'case_index': index,
            'profile': profile, 'wire': wire, 'warm_ms': warm_ms, 'raw': raw, 'plan': plan,
            'first_content_ms': first_ms, 'first_reply_field_character_ms': speech_ms,
            'elapsed_ms': round((time.monotonic()-start)*1000), 'usage': usage, 'finish_reason': finish,
            'expected_action': expected, 'action_matches': plan.get('action') == expected})
        out.write_text(json.dumps({'scope': 'Exact frozen actual GUI messages/state/history/options; only schema generation order changes. Each measured request follows a separately reported genuine one-token preparation. Reply-field character is a wire timing, not a native UI timing. Meaning reviewed separately; no global semantic/FPS proof.', 'rows': rows}, ensure_ascii=False, indent=2), encoding='utf-8')
        print(json.dumps({key: rows[-1][key] for key in ('case_index', 'profile', 'plan', 'warm_ms',
            'first_reply_field_character_ms', 'elapsed_ms', 'action_matches')}, ensure_ascii=False), flush=True)
