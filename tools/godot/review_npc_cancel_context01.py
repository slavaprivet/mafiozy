"""Compare exact saved payloads and native graphical cancellation lifecycle evidence."""
import argparse
import hashlib
import json
from pathlib import Path


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def state(system):
    prefix = 'Достоверные сведения о тебе: '
    line = next(x for x in system.splitlines() if x.startswith(prefix))
    return json.loads(line[len(prefix):].removesuffix('.'))


def inspect(folder):
    execution = read(folder.parent / (folder.name + '_run') / 'SCHEDULER_RUN.json')
    observation = read(folder / 'OBSERVATION.json')
    capture = read(folder / 'CANCEL_CONTEXT.json')
    before = read(folder / 'SOURCE_BEFORE.json')['selected_source_files']
    after = read(folder / 'SOURCE_AFTER.json')['selected_source_files']
    # This is the exact existing close/cancel/E-reopen sequence, before ordinary
    # history-building and later deliberate cancellation/death/reload tests.
    row = next(x for x in capture['rows'] if x['message'] == 'Ты кто?')
    prep = row['payload_before_typing']
    real = row['payload_after_submit']
    return {
        'name': folder.name,
        'child_seconds': execution['elapsed_seconds'],
        'observation_seconds': observation['elapsed_seconds'],
        'checks': len(observation['checks']),
        'failed_checks': [x for x in observation['checks'] if not x['passed']],
        'stderr_bytes': execution['stderr_bytes'],
        'exit_code': execution['exit_code'],
        'selected_source_stable': before == after,
        'selected_source_count': len(before),
        'source_after': after,
        'genuine_replies': len(observation['turns']),
        'preparation_state': state(prep['messages'][0]['content']),
        'actual_state_before_typing': row['state_before_typing'],
        'foreground_state': state(real['messages'][0]['content']),
        'preparation_and_foreground_system_equal': row['system_equal'],
        'foreground_payload': real,
        'reply_ok': row['reply_ok'],
        'stats': row['stats'],
        'all_captured_reply_stats': [{'message': x['message'], 'stats': x.get('stats', {}),
                                      'reply_ok': x.get('reply_ok')} for x in capture['rows']],
        'runtime': read(folder / 'RUNTIME_RECORD.json')['record'],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', type=Path, required=True)
    parser.add_argument('--candidate', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    if args.out.exists():
        parser.error('Use a new evidence path')
    baseline, candidate = inspect(args.baseline), inspect(args.candidate)
    changed = [p for p, sha in baseline['source_after'].items()
               if candidate['source_after'].get(p) != sha]
    checks = {
        'same_actual_foreground_payload': baseline['foreground_payload'] == candidate['foreground_payload'],
        'baseline_movement_mismatch_reproduced': not baseline['preparation_and_foreground_system_equal']
            and baseline['preparation_state']['перемещение сейчас'] == 'движется'
            and baseline['foreground_state']['перемещение сейчас'] == 'стоит на месте',
        'candidate_system_prefix_matches': candidate['preparation_and_foreground_system_equal'],
        'candidate_did_not_change_actual_foreground_state': baseline['foreground_state'] == candidate['foreground_state'],
        'candidate_real_reply_and_checks': candidate['reply_ok'] and not candidate['failed_checks']
            and candidate['exit_code'] == 0 and candidate['stderr_bytes'] == 0,
        'sources_stable': baseline['selected_source_stable'] and candidate['selected_source_stable'],
        'only_conversation_source_changed': changed == ['res://scripts/npc/conversation01.gd'],
        'normal_runtime_profile_same': all(baseline['runtime'].get(k) == candidate['runtime'].get(k)
            for k in ['model', 'gpu_layers', 'context', 'threads', 'batch_threads', 'batch_tokens',
                      'microbatch_tokens', 'backend', 'test_slot_maintenance', 'trial_larger']),
        'separate_model_processes': baseline['runtime']['pid'] != candidate['runtime']['pid']
            and baseline['runtime']['started_utc'] != candidate['runtime']['started_utc'],
    }
    paths = [folder / f for folder in [args.baseline, args.candidate]
             for f in ['CANCEL_CONTEXT.json', 'OBSERVATION.json', 'SOURCE_BEFORE.json', 'SOURCE_AFTER.json',
                       'RUNTIME_RECORD.json']]
    result = {'scope': 'Matched actual request payload in real graphical native-input lifecycle. '
              'No universal latency, semantic quality or full sandbox acceptance.',
              'baseline': baseline, 'candidate': candidate, 'checks': checks,
              'matched_evidence_passed': all(checks.values()),
              'input_sha256': {str(p): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}}
    args.out.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps({'matched_evidence_passed': result['matched_evidence_passed'],
                      'checks': checks, 'old_full_ms': baseline['stats']['elapsed_ms'],
                      'new_full_ms': candidate['stats']['elapsed_ms']}))


if __name__ == '__main__':
    main()
