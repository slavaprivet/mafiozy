"""Install pinned CPU runtime and an attributed GGUF model outside the repository."""
import argparse
import hashlib
import http.client
import json
from pathlib import Path
import shutil
import time
import urllib.request
import urllib.error
import zipfile

ROOT = Path('D:/KnightLocalAI')
RUNTIME = ('llama-b13368-bin-win-cpu-x64.zip',
     'https://github.com/ggml-org/llama.cpp/releases/download/b13368/llama-b13368-bin-win-cpu-x64.zip',
     27446602, '6ddc1b22f4d41c191097cb1474e6ccc64d76f006c2b178cb04c61e64cddc103f')
MODELS = {
    'small': ('qwen2.5-1.5b-instruct-q4_k_m.gguf',
     'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/91cad51170dc346986eccefdc2dd33a9da36ead9/qwen2.5-1.5b-instruct-q4_k_m.gguf',
     1117320736, '6a1a2eb6d15622bf3c96857206351ba97e1af16c30d7a74ee38970e434e9407e'),
    'balanced': ('Qwen3-4B-Instruct-2507-Q4_K_M.gguf',
     'https://huggingface.co/lmstudio-community/Qwen3-4B-Instruct-2507-GGUF/resolve/4edb920b6f14e3b9284d4502a6485103d72cde05/Qwen3-4B-Instruct-2507-Q4_K_M.gguf',
     2497280448, '8cdb57cbb880d313736a9bc4e3d3d2485f145b5e19cf33783746e753e82641fc'),
    'russian': ('QVikhr-3-4B-Instruction-Q4_K_M.gguf',
     'https://huggingface.co/Vikhrmodels/QVikhr-3-4B-Instruction-GGUF/resolve/ab5a2e9090cd1643ea48f3eb86d7b8fde8df8db6/QVikhr-3-4B-Instruction-Q4_K_M.gguf',
     2497281088, '9d131e93d5c4841346a6965610daebb698218a1cec83c36f6b1d4829c25d6425'),
    'modern': ('Qwen3.5-4B-Q4_K_M.gguf',
     'https://huggingface.co/ggml-org/Qwen3.5-4B-GGUF/resolve/8d43d974efc48399cb58957ad49c8b26bf5a109c/Qwen3.5-4B-Q4_K_M.gguf',
     3032091584, '217002fa8008ef4fc6d548353a3aebef055a96e6ff8e0e2c0953ef8254a89c14'),
    'larger': ('Qwen3.5-9B-Q4_K_M.gguf',
     'https://huggingface.co/lmstudio-community/Qwen3.5-9B-GGUF/resolve/1379f25c6b505a3fc737bd7818cb09389cf807c1/Qwen3.5-9B-Q4_K_M.gguf',
     5627044256, 'cd76ec205963b3b33350093e6904d9de16c4e666fd104e1f632d25c7f15f2a13'),
}


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def download_verified(target, url, size, expected, attempts=4):
    """Resume transient failures; never discard partial data or promote bad bytes."""
    partial = target.with_suffix(target.suffix + '.partial')
    started = time.monotonic()
    for attempt in range(attempts):
        count = partial.stat().st_size if partial.exists() else 0
        if count == size:
            if sha(partial) != expected:
                raise RuntimeError('Complete partial failed SHA256; preserved: ' + target.name)
            partial.replace(target)
            return
        if count > size:
            raise RuntimeError('Partial exceeds pinned size; preserved: ' + target.name)
        print(f'Download {target.name}: offset {count}/{size}, attempt {attempt + 1}/{attempts}', flush=True)
        request = urllib.request.Request(url, headers={'Range': f'bytes={count}-'} if count else {})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                if count:
                    content_range = response.headers.get('Content-Range', '')
                    if response.status != 206:
                        raise RuntimeError('Server ignored resume range; existing partial preserved')
                    if not content_range.startswith(f'bytes {count}-') or not content_range.endswith(f'/{size}'):
                        raise RuntimeError('Invalid resume range; existing partial preserved')
                last_report = count
                with partial.open('ab' if count else 'wb') as output:
                    while chunk := response.read(1024 * 1024):
                        count += len(chunk)
                        if count > size or time.monotonic() - started > 5400:
                            raise RuntimeError('Download exceeded pinned size/time; partial preserved')
                        output.write(chunk)
                        if count - last_report >= 64 * 1024 * 1024:
                            print(target.name, count, '/', size, flush=True)
                            last_report = count
            if count != size:
                raise ConnectionError(f'Transfer ended early at {count}/{size}')
        except (ConnectionError, TimeoutError, http.client.IncompleteRead, urllib.error.URLError) as error:
            if isinstance(error, urllib.error.HTTPError) and error.code not in (408, 429, 500, 502, 503, 504):
                raise
            if attempt + 1 >= attempts or time.monotonic() - started > 5400:
                raise
            print(f'Transfer interrupted ({type(error).__name__}); saved partial retained, retrying', flush=True)
            time.sleep(min(2 ** attempt, 8))
            continue
        if sha(partial) != expected:
            raise RuntimeError('Downloaded file failed SHA256; partial preserved: ' + target.name)
        partial.replace(target)
        return
    raise RuntimeError('Download did not complete; partial preserved')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', choices=MODELS, default='balanced')
    parser.add_argument('--stage-only', action='store_true',
                        help='Verify/install a candidate without changing the active receipt or running server')
    args = parser.parse_args()
    if args.model == 'larger' and not args.stage_only:
        parser.error('The larger candidate is staging-only: use --stage-only; memory/in-game acceptance is unproven')
    files = [RUNTIME, MODELS[args.model]]
    ROOT.mkdir(parents=True, exist_ok=True)
    receipt = {'runtime': 'llama.cpp b13368 Windows CPU x64',
               'model': MODELS[args.model][0], 'variant': args.model, 'files': []}
    if args.model == 'larger':
        name, _, size, expected = MODELS[args.model]
        target = ROOT / name
        partial = target.with_suffix(target.suffix + '.partial')
        complete = target.is_file() and target.stat().st_size == size and sha(target) == expected
        remaining = 0 if complete else max(0, size - (partial.stat().st_size if partial.exists() else 0))
        free = shutil.disk_usage(ROOT).free
        reserve = 2 * 1024 ** 3
        if free < remaining + reserve:
            raise RuntimeError('Insufficient staging space with 2GiB reserve; existing files and active profile preserved')
        receipt['staging_disk'] = {'free_bytes': free, 'remaining_bytes': remaining, 'reserve_bytes': reserve}
        print('Staging larger candidate only:', json.dumps(receipt['staging_disk']), flush=True)
    for name, url, size, expected in files:
        target = ROOT / name
        partial = target.with_suffix(target.suffix + '.partial')
        # A previous process may have finished writing before receipt/finalization.
        # Verify that complete file before considering any network transfer.
        if not target.exists() and partial.is_file() and partial.stat().st_size == size:
            if sha(partial) != expected:
                raise RuntimeError('Complete partial failed SHA256; preserved for inspection: ' + name)
            partial.replace(target)
        if not (target.is_file() and target.stat().st_size == size and sha(target) == expected):
            download_verified(target, url, size, expected)
        receipt['files'].append({'path': str(target), 'source': url,
                                 'bytes': size, 'sha256': expected, 'verified': True})
        print('Verified', name, flush=True)
    runtime = ROOT / 'llama-b13368'
    runtime.mkdir(exist_ok=True)
    if not (runtime / 'llama-server.exe').exists():
        with zipfile.ZipFile(ROOT / RUNTIME[0]) as archive:
            for item in archive.infolist():
                if not (runtime / item.filename).resolve().is_relative_to(runtime.resolve()):
                    raise RuntimeError('Archive path outside runtime')
            archive.extractall(runtime)
    base = ('https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/'
            '91cad51170dc346986eccefdc2dd33a9da36ead9/') if args.model == 'small' else (
            'https://huggingface.co/Qwen/Qwen3-4B-Instruct-2507/resolve/'
            'cdbee75f17c01a7cc42f958dc650907174af0554/')
    if args.model == 'modern':
        base = ('https://huggingface.co/Qwen/Qwen3.5-4B/resolve/'
                '851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a/')
    if args.model == 'larger':
        base = ('https://huggingface.co/Qwen/Qwen3.5-9B/resolve/'
                'c202236235762e1c871ad0ccb60c8ee5ba337b9a/')
    for name in ['LICENSE', 'README.md'] + (['QUANTIZATION.md'] if args.model == 'larger' else []):
        # The Russian finetune declares Apache-2.0 in its card; retain that card
        # and the upstream Apache license. Never silently omit attribution.
        url = ('https://huggingface.co/Vikhrmodels/QVikhr-3-4B-Instruction/resolve/'
               'b2a4232a1f3e5833ee0c48450374201f4a07eab7/README.md') \
            if args.model == 'russian' and name == 'README.md' else base + name
        if args.model == 'larger' and name == 'QUANTIZATION.md':
            url = ('https://huggingface.co/lmstudio-community/Qwen3.5-9B-GGUF/resolve/'
                   '1379f25c6b505a3fc737bd7818cb09389cf807c1/README.md')
        with urllib.request.urlopen(url, timeout=60) as response:
            (ROOT / (args.model + '-' + name)).write_bytes(response.read(256 * 1024))
        receipt.setdefault('attribution', []).append({
            'path': str(ROOT / (args.model + '-' + name)), 'source': url,
            'sha256': sha(ROOT / (args.model + '-' + name))})
    receipt['server'] = str(next(runtime.rglob('llama-server.exe')))
    receipt['server_sha256'] = sha(Path(receipt['server']))
    receipt['model_file'] = str(ROOT / MODELS[args.model][0])
    (ROOT / ('INSTALL_' + args.model + '.json')).write_text(
        json.dumps(receipt, ensure_ascii=False, indent=2), encoding='utf-8')
    if not args.stage_only:
        (ROOT / 'INSTALL_RECEIPT.json').write_text(
            json.dumps(receipt, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(receipt, ensure_ascii=False), flush=True)


if __name__ == '__main__':
    main()
