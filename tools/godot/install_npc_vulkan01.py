"""Stage a pinned official Vulkan runtime; do not start or replace a model server."""
import hashlib
import json
from pathlib import Path
import urllib.request
import zipfile

ROOT = Path('D:/KnightLocalAI')
NAME = 'llama-b13368-bin-win-vulkan-x64.zip'
URL = 'https://github.com/ggml-org/llama.cpp/releases/download/b13368/' + NAME
SIZE = 30696248
SHA = '77549767d85ad0fa04d8c5823394baad7b24ee032e2f444b065c65d51e125a07'


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def main():
    ROOT.mkdir(exist_ok=True)
    archive_path = ROOT / NAME
    partial = archive_path.with_suffix('.zip.partial')
    if not archive_path.exists() and partial.is_file() and partial.stat().st_size == SIZE and sha(partial) == SHA:
        partial.replace(archive_path)
    if not archive_path.exists():
        with urllib.request.urlopen(URL, timeout=60) as response, partial.open('wb') as output:
            count = 0
            while chunk := response.read(1024 * 1024):
                count += len(chunk)
                if count > SIZE:
                    raise RuntimeError('Archive exceeded pinned size; preserved partial')
                output.write(chunk)
        if count != SIZE or sha(partial) != SHA:
            raise RuntimeError('Archive size/hash mismatch; preserved partial')
        partial.replace(archive_path)
    if archive_path.stat().st_size != SIZE or sha(archive_path) != SHA:
        raise RuntimeError('Existing archive differs from official pin; preserved')
    runtime = ROOT / 'llama-b13368-vulkan'
    receipt_path = ROOT / 'RUNTIME_vulkan.json'
    if runtime.exists() and any(runtime.iterdir()):
        if not receipt_path.is_file():
            raise RuntimeError('Nonempty runtime without receipt; preserved')
        receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
        for item in receipt['files']:
            path = Path(item['path'])
            if not path.resolve().is_relative_to(runtime.resolve()) or sha(path) != item['sha256']:
                raise RuntimeError('Existing extracted runtime changed; preserved')
        print('Existing pinned Vulkan runtime verified; no process started', flush=True)
        return
    runtime.mkdir(exist_ok=True)
    with zipfile.ZipFile(archive_path) as archive:
        for item in archive.infolist():
            if not (runtime / item.filename).resolve().is_relative_to(runtime.resolve()):
                raise RuntimeError('Archive path outside dedicated runtime')
        archive.extractall(runtime)
    servers = list(runtime.rglob('llama-server.exe'))
    if len(servers) != 1:
        raise RuntimeError('Expected exactly one server; files preserved')
    files = [{'path': str(path), 'bytes': path.stat().st_size, 'sha256': sha(path)}
             for path in sorted(runtime.rglob('*')) if path.is_file()]
    receipt = {'runtime': 'llama.cpp b13368 Windows Vulkan x64', 'backend': 'vulkan',
               'root': str(runtime), 'server': str(servers[0]), 'server_sha256': sha(servers[0]),
               'archive': {'path': str(archive_path), 'source': URL, 'bytes': SIZE, 'sha256': SHA},
               'files': files, 'status': 'staged only, GPU compatibility and live game performance unproven'}
    receipt_path.write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'runtime': str(runtime), 'files_verified': len(files),
                      'server_sha256': receipt['server_sha256'], 'started': False}), flush=True)


if __name__ == '__main__':
    main()
