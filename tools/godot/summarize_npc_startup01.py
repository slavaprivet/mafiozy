"""Summarize saved native graphical runs; never generates model responses."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def summarize(root, name):
    folder = root / name
    execution = read(root / (name + '_run') / 'SCHEDULER_RUN.json')
    observation = read(folder / 'OBSERVATION.json')
    first = read(folder / 'IMMEDIATE_FIRST.json')
    before = read(folder / 'SOURCE_BEFORE.json')['selected_source_files']
    after = read(folder / 'SOURCE_AFTER.json')['selected_source_files']
    events = first['events']
    stats = first['stats']
    marks = {e['kind']: e['ms'] for e in events}
    return {
        'name': name,
        'scheduler_exit': execution['exit_code'],
        'child_seconds': execution['elapsed_seconds'],
        'observation_seconds': observation['elapsed_seconds'],
        'stderr_bytes': execution['stderr_bytes'],
        'checks': len(observation['checks']),
        'failed_checks': [x for x in observation['checks'] if not x['passed']],
        'selected_source_stable': before == after,
        'selected_source_count': len(before),
        'genuine_replies': len(observation['turns']),
        'first_token_ms_after_send': stats['first_token_ms'],
        'full_reply_ms_after_send': stats['elapsed_ms'],
        'output_tokens': stats['usage']['completion_tokens'],
        'cached_tokens': stats['usage']['prompt_tokens_details']['cached_tokens'],
        'dialogue_open_ms_from_process': marks['opened'],
        'first_text_ms_from_process': marks['request_started'] + stats['first_token_ms'],
        'full_reply_ms_from_process': marks['request_finished'],
        'prepared_before_typing': first['before']['prepared_before_typing'],
        'preparation_adoptions': [e for e in events if e['kind'] == 'preparation_adopted'],
        'first_reply': first['reply'],
        'runtime_record': read(folder / 'RUNTIME_RECORD.json')['record'],
    }


def resources(path, child):
    pid = child['pid']
    created = (int(child['creation_filetime']) - 116444736000000000) / 10000000
    def same_process(process):
        if process['pid'] != pid:
            return False
        started = datetime.datetime.fromisoformat(process['started'].replace('Z', '+00:00')).timestamp()
        return abs(started - created) < .01
    rows = [json.loads(x) for x in path.read_text(encoding='utf-8-sig').splitlines() if x.strip()]
    matched = [x for x in rows if any(same_process(p) for p in x.get('processes', []))]
    gpu = []
    for row in matched:
        for line in row.get('gpu_sample', {}).get('csv_rows', []):
            fields = line.split(',')
            if len(fields) >= 5:
                try:
                    gpu.append(int(fields[2].strip()))
                except ValueError:
                    pass
    return {'scope': 'Samples with the exact graphical child PID and creation time only; not a full FPS acceptance',
            'pid': pid, 'creation_filetime': child['creation_filetime'],
            'total_samples': len(rows), 'matched_samples': len(matched),
            'min_free_ram_kib': min((x['free_ram_kib'] for x in matched), default=None),
            'max_total_gpu_used_mib': max(gpu, default=None)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--runs', nargs='+', required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--resources', type=Path)
    parser.add_argument('--resource-run', help='Explicit run corresponding to the resource log')
    args = parser.parse_args()
    if args.out.exists():
        parser.error('Use a new output path; raw reviews are preserved')
    result = {'scope': 'Observed local comparison only. Same native auto-open/input path. '
              'Process clocks include the fixture startup delay and scene construction. '
              'Different sampled answer lengths affect full-reply latency. '
              'No universal speed, semantic quality or full sandbox acceptance.',
              'runs': [summarize(args.root, n) for n in args.runs]}
    if args.resources:
        if args.resource_run not in args.runs:
            parser.error('--resources requires --resource-run naming one of --runs')
        execution = read(args.root / (args.resource_run + '_run') / 'SCHEDULER_RUN.json')
        result['resources'] = resources(args.resources, execution['child'])
        result['resources']['run'] = args.resource_run
    result['input_sha256'] = {
        str(p.relative_to(args.root)): hashlib.sha256(p.read_bytes()).hexdigest()
        for n in args.runs for p in [args.root/n/'IMMEDIATE_FIRST.json', args.root/n/'OBSERVATION.json',
                                    args.root/(n+'_run')/'SCHEDULER_RUN.json']}
    args.out.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({'runs': len(result['runs']), 'output': str(args.out)}))


if __name__ == '__main__':
    main()
