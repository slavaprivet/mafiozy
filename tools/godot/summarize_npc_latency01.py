"""Summarize actual recorded inference, without claiming a matched FPS benchmark."""
import json
from pathlib import Path
import statistics

ROOT = Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / 'docs/ai/LIVING_NPC01_20261229'


def main():
    rows = []
    for name in ['live_4b01', 'live_4b02']:
        path = EVIDENCE / name / 'OBSERVATION.json'
        recorded = json.loads(path.read_text(encoding='utf-8-sig'))
        turns = recorded['turns']
        elapsed = [t['elapsed_ms'] for t in turns if t.get('passed')]
        first = [t['stats']['first_token_ms'] for t in turns
                 if t.get('passed') and t['stats'].get('first_token_ms', -1) >= 0]
        rows.append({'run': name, 'input': str(path), 'observed_seconds': recorded['elapsed_seconds'],
                     'successful_transport_turns': len(elapsed),
                     'full_reply_median_ms': statistics.median(elapsed),
                     'full_reply_min_ms': min(elapsed), 'full_reply_max_ms': max(elapsed),
                     'first_token_median_ms': statistics.median(first),
                     'engine_assertion_failures': [c for c in recorded['checks'] if not c['passed']],
                     'semantic_acceptance': False})
    output = {'runs': rows, 'median_method': 'Arithmetic mean of the middle two for even samples',
              'limits': 'Observational comparison: prompt wording and cache warmness differ. '
                        'Transport checks do not prove semantic quality. Not an FPS acceptance.'}
    (EVIDENCE / 'LATENCY_COMPARISON_4B.json').write_text(
        json.dumps(output, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(output, ensure_ascii=False))


if __name__ == '__main__':
    main()
