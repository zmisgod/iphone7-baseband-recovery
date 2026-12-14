#!/usr/bin/env python3
import argparse
import plistlib
import re
from pathlib import Path
from typing import Optional

PATTERN = bytes([
    0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
])
PATCHED_PATTERN = b'\x00' * 16 + PATTERN[16:]
D0_SEQUENCE = bytes([0xD0, 0x07, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
MIN_OFFSET = 0x700


def find_patch_position(data: bytes, pattern: bytes) -> Optional[int]:
    position = 0
    matches = []
    while True:
        position = data.find(D0_SEQUENCE, position)
        if position == -1:
            break
        if position >= MIN_OFFSET:
            candidate = data.rfind(pattern, 0, position)
            if candidate >= MIN_OFFSET and candidate not in matches:
                matches.append(candidate)
        position += 1
    if len(matches) != 1:
        return None
    return matches[0]


def patch_file(input_path: Path, output_path: Path) -> None:
    raw = input_path.read_bytes()
    plist = plistlib.loads(raw)
    model_match = re.search(rb'iPhone\d{1,2},\d{1,2}', raw)
    model = model_match.group(0).decode() if model_match else 'unknown'
    build = plist.get('CacheVersion', 'unknown')
    if model not in ('iPhone9,1', 'iPhone9,3'):
        raise ValueError(f'仅支持 iPhone 7，检测到：{model}')
    if not isinstance(build, str) or not build.startswith('19'):
        raise ValueError(f'仅支持 iOS 15 缓存，检测到 CacheVersion：{build}')
    cache = plist.get('CacheData')
    if not isinstance(cache, bytes) or not cache:
        raise ValueError('CacheData 缺失或为空')

    patched = bytearray(cache)
    position = find_patch_position(cache, PATTERN)
    already_patched = False
    if position is None:
        position = cache.find(PATCHED_PATTERN, MIN_OFFSET)
        if position == -1:
            raise ValueError('未找到唯一的 AP demotion 补丁位置')
        already_patched = True
    if not already_patched:
        patched[position:position + 16] = b'\x00' * 16

    changes = [index for index, (before, after) in enumerate(zip(cache, patched)) if before != after]
    if not already_patched and (len(changes) != 2 or any(cache[index] != 1 or patched[index] != 0 for index in changes)):
        raise ValueError('补丁变化不符合预期，已停止')

    updated = dict(plist)
    updated['CacheData'] = bytes(patched)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(plistlib.dumps(updated, fmt=plistlib.FMT_BINARY))
    verified = plistlib.loads(output_path.read_bytes())
    if verified['CacheData'] != bytes(patched):
        raise ValueError('输出文件回读校验失败')
    if any(verified[key] != value for key, value in plist.items() if key != 'CacheData'):
        raise ValueError('CacheData 之外的字段发生变化')

    offsets = ', '.join(hex(index) for index in changes) if changes else '无变化'
    print(f'Model: {model}')
    print(f'Build: {build}')
    print(f'Patch position: {hex(position)}')
    print(f'Changed offsets: {offsets}')
    print('Status: already patched' if already_patched else 'Status: patched')
    print(f'Output: {output_path}')


def main() -> None:
    parser = argparse.ArgumentParser(description='Patch iPhone 7 iOS 15 MobileGestalt AP demotion bits')
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    patch_file(args.input, args.output)


if __name__ == '__main__':
    main()
