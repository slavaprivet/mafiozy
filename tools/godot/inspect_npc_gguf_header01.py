"""Bounded read-only GGUF header inspection; never loads or verifies model data."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct

SCALARS = {0: 'B', 1: 'b', 2: 'H', 3: 'h', 4: 'I', 5: 'i',
           6: 'f', 7: '?', 10: 'Q', 11: 'q', 12: 'd'}


class HeaderReader:
    def __init__(self, stream, available):
        self.stream = stream
        self.limit = min(available, 64 * 1024 * 1024)

    def read(self, size):
        if size < 0 or self.stream.tell() + size > self.limit:
            raise ValueError('Incomplete header or 64MiB inspection bound exceeded')
        value = self.stream.read(size)
        if len(value) != size:
            raise ValueError('Incomplete header')
        return value

    def skip(self, size):
        if size < 0 or self.stream.tell() + size > self.limit:
            raise ValueError('Incomplete header or inspection bound exceeded')
        self.stream.seek(size, 1)

    def number(self, fmt):
        return struct.unpack('<' + fmt, self.read(struct.calcsize('<' + fmt)))[0]

    def string(self, keep):
        size = self.number('Q')
        if size > 16 * 1024 * 1024:
            raise ValueError('Oversize GGUF string')
        if keep:
            return self.read(size).decode('utf-8')
        self.skip(size)
        return None

    def value(self, kind, keep=False, depth=0):
        if depth > 4:
            raise ValueError('Excessive metadata nesting')
        if kind in SCALARS:
            if keep:
                return self.number(SCALARS[kind])
            self.skip(struct.calcsize('<' + SCALARS[kind]))
            return None
        if kind == 8:
            return self.string(keep)
        if kind == 9:
            element = self.number('I')
            count = self.number('Q')
            if count > 1000000:
                raise ValueError('Oversize metadata array')
            if keep and count <= 256:
                return [self.value(element, True, depth + 1) for _ in range(count)]
            if element in SCALARS:
                self.skip(count * struct.calcsize('<' + SCALARS[element]))
            else:
                for _ in range(count):
                    self.value(element, False, depth + 1)
            return {'array_length': count, 'element_type': element} if keep else None
        raise ValueError('Unsupported GGUF metadata type')


def inspect(path, expected_size):
    with path.open('rb') as stream:
        available = stream.seek(0, 2)
        stream.seek(0)
        if expected_size < available:
            raise ValueError('Observed file exceeds expected pinned size')
        reader = HeaderReader(stream, available)
        if reader.read(4) != b'GGUF' or reader.number('I') != 3:
            raise ValueError('Expected little-endian GGUFv3')
        tensor_count, metadata_count = reader.number('Q'), reader.number('Q')
        if not 0 < tensor_count <= 100000 or metadata_count > 100000:
            raise ValueError('Unsupported header counts')
        metadata = {}
        for _ in range(metadata_count):
            key = reader.string(True)
            keep = key in {'general.architecture', 'general.name', 'general.file_type',
                           'general.quantization_version', 'general.alignment', 'tokenizer.ggml.tokens'} \
                or key.startswith(('qwen', 'llama.'))
            value = reader.value(reader.number('I'), keep)
            if keep:
                metadata[key] = value
        tensors = []
        for _ in range(tensor_count):
            name, dimensions = reader.string(True), reader.number('I')
            if not 0 < dimensions <= 8:
                raise ValueError('Unsupported tensor dimensions')
            shape = [reader.number('Q') for _ in range(dimensions)]
            kind, offset = reader.number('I'), reader.number('Q')
            tensors.append({'name': name, 'shape': shape, 'ggml_type': kind, 'offset': offset})
        alignment = int(metadata.get('general.alignment', 32))
        if alignment <= 0 or alignment > 4096 or alignment & (alignment - 1):
            raise ValueError('Invalid data alignment')
        data_start = (stream.tell() + alignment - 1) // alignment * alignment
        stream.seek(0)
        header_sha = hashlib.sha256(reader.read(data_start)).hexdigest()
    tensors.sort(key=lambda t: t['offset'])
    blocks, shared = {}, []
    data_size = expected_size - data_start
    for index, tensor in enumerate(tensors):
        end = tensors[index + 1]['offset'] if index + 1 < len(tensors) else data_size
        if not 0 <= tensor['offset'] < end <= data_size:
            raise ValueError('Non-unique/out-of-range tensor intervals')
        length = end - tensor['offset']
        block = re.match(r'^blk\.(\d+)\.', tensor['name'])
        if block:
            number = int(block.group(1))
            entry = blocks.setdefault(number, {'serialized_bytes_including_alignment': 0, 'tensor_count': 0})
            entry['serialized_bytes_including_alignment'] += length
            entry['tensor_count'] += 1
        else:
            shared.append({**tensor, 'serialized_bytes_including_alignment': length})
    layer_counts = [v for k, v in metadata.items() if k.endswith('.block_count')]
    if len(layer_counts) != 1 or sorted(blocks) != list(range(int(layer_counts[0]))):
        raise ValueError('Layer metadata/tensor grouping inconsistent')
    layers = int(layer_counts[0])
    offload = {}
    for count in [0, 8, 12, 16, 20, 24]:
        if count <= layers:
            offload[str(count)] = sum(v['serialized_bytes_including_alignment'] for k, v in blocks.items() if k >= layers - count)
    return {'scope': 'Read-only bounded header/offset inspection. Serialized intervals include alignment; not GPU allocation, full-file verification, inference or RAM/VRAM-fit acceptance.',
            'path': str(path.resolve()), 'observed_file_bytes': available, 'expected_file_bytes': expected_size,
            'complete_at_observation': available == expected_size, 'full_file_sha256_checked': False,
            'header_bytes': data_start, 'header_sha256': header_sha,
            'metadata': metadata, 'tensor_count': tensor_count, 'blocks': blocks,
            'shared_tensors': shared, 'last_n_layers_serialized_bytes': offload}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input', type=Path, required=True)
    parser.add_argument('--expected-size', type=int, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('Existing evidence preserved; use a new output')
    report = inspect(args.input, args.expected_size)
    with args.output.open('x', encoding='utf-8') as target:
        json.dump(report, target, indent=2, ensure_ascii=False)
        target.write('\n')
    print(json.dumps({key: report[key] for key in ['observed_file_bytes', 'complete_at_observation',
        'header_bytes', 'tensor_count', 'last_n_layers_serialized_bytes']}))


if __name__ == '__main__':
    main()
