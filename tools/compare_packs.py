#!/usr/bin/env python3
"""Compare two local Godot 4.8 desktop PCKs from the same game revision.

This is a build diagnostic for trusted, locally exported packs. It never
rewrites IDs or files. Use the release checksums to verify a distribution.
"""

import argparse
import ctypes
from ctypes.util import find_library
from functools import lru_cache
import hashlib
from pathlib import Path
import struct


def require(ok, message):
    if not ok:
        raise ValueError(message)


def entries(file):
    """Read our desktop template's v4 directory with relative offsets."""
    file.seek(0, 2)
    size = file.tell()
    file.seek(0)
    magic, version, major, minor, patch, flags, base, index = struct.unpack("<4s5I2Q", file.read(40))
    require((magic, version, major, minor, flags) == (b"GDPC", 4, 4, 8, 2), "Unexpected PCK format")
    require(40 <= base <= index < size, "Unexpected directory offset")
    file.seek(index)
    count, = struct.unpack("<I", file.read(4))
    require(0 < count < 100_000, "Unexpected directory size")
    result = {}
    for _ in range(count):
        length, = struct.unpack("<I", file.read(4))
        require(0 < length <= 4096, "Unexpected path length")
        path = file.read(length).rstrip(b"\0").decode()
        require(path and path not in result, f"Duplicate or empty path {path!r}")
        offset, length, digest, mode = struct.unpack("<QQ16sI", file.read(36))
        require(not mode and base + offset + length <= index, f"Unsupported entry {path}")
        result[path] = (base + offset, length, digest)
    require(file.tell() == size, "Unexpected trailing bytes")
    return patch, result


def payload(file, entry, path):
    start, size, digest = entry
    file.seek(start)
    data = file.read(size)
    # The PCK format records this checksum. Equivalence is checked directly.
    require(len(data) == size and hashlib.md5(data, usedforsecurity=False).digest() == digest,
            f"Internal checksum mismatch in {path}")
    return data


@lru_cache(maxsize=1)
def zstd():
    library = find_library("zstd")
    if not library:
        raise RuntimeError("Install libzstd to compare compressed scenes.")
    decompress = ctypes.CDLL(library).ZSTD_decompress
    decompress.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
    decompress.restype = ctypes.c_size_t
    return decompress


def scene(data):
    """Unpack RSCC's independently compressed blocks, or accept plain RSRC."""
    if data.startswith(b"RSRC") and data.endswith(b"RSRC"):
        return data
    require(data[:4] == data[-4:] == b"RSCC", "Unsupported scene encoding")
    codec, block, length = struct.unpack_from("<III", data, 4)
    require(codec == 2 and block == 4096 and 0 < length <= 256 << 20, "Unsupported compression")
    count = length // block + 1
    sizes = struct.unpack_from(f"<{count}I", data, 16)
    offset = 16 + 4 * count
    require(offset + sum(sizes) + 4 == len(data), "Invalid block table")
    buffer = ctypes.create_string_buffer(block)
    decoded = bytearray()
    decompress = zstd()
    for size in sizes:
        actual = decompress(buffer, block, data[offset:offset + size], size)
        require(actual == min(block, length - len(decoded)), "Unexpected Zstandard block size")
        decoded.extend(buffer.raw[:actual])
        offset += size
    require(len(decoded) == length, "Unexpected scene length")
    return decoded


def node_ids(data):
    # Only the integer values of the unique node_ids field are variable.
    # Check its type, its neighbours and the separate declared node count.
    nodes = struct.pack("<II", 5, 11) + b"node_count\0" + struct.pack("<I", 3)
    marker = struct.pack("<II", 5, 9) + b"node_ids\0" + struct.pack("<I", 32)
    connections = struct.pack("<II", 5, 11) + b"conn_count\0"
    require(data.count(nodes) == data.count(marker) == 1, "Ambiguous scene fields")
    offset = data.index(nodes) + len(nodes)
    total, = struct.unpack_from("<I", data, offset)
    at = data.index(marker) + len(marker)
    count, = struct.unpack_from("<I", data, at)
    first = at + 4
    end = first + 4 * count
    require(0 < total == count and offset < at and data.startswith(connections, end),
            "Unexpected PackedScene field bounds")
    ids = struct.unpack_from(f"<{count}I", data, first)
    require(len(set(ids)) == count, "Duplicate scene node ID")
    return first, end


def compare(first, second):
    patch, left = entries(first)
    other_patch, right = entries(second)
    require(patch == other_patch and left.keys() == right.keys(), "Build versions or file sets differ")
    changed = assigned = 0
    for key in left:
        a = payload(first, left[key], key)
        b = payload(second, right[key], key)
        if a == b:
            continue
        require(key.endswith(".scn"), f"Different resource {key}")
        try:
            a, b = scene(a), scene(b)
            start, stop = node_ids(a)
            require((start, stop) == node_ids(b), "Node ID arrays differ in shape or position")
            require(a[:start] == b[:start] and a[stop:] == b[stop:], "Changes outside node_ids")
        except (ValueError, struct.error) as error:
            raise ValueError(f"{key} · {error}") from error
        assigned += (stop - start) // 4
        changed += 1
    return len(left), changed, assigned


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("rebuild", type=Path)
    args = parser.parse_args()
    try:
        with args.original.open("rb") as a, args.rebuild.open("rb") as b:
            count, changed, assigned = compare(a, b)
    except (OSError, RuntimeError, ValueError, struct.error) as error:
        raise SystemExit(f"Comparison failed · {error}") from error
    print(f"{count:,} entries checked, {count - changed:,} identical payloads")
    if changed:
        print(f"{changed} differing scene files contain {assigned:,} node IDs.")
        print("All scene bytes outside those ID arrays match after decompression.")


if __name__ == "__main__":
    main()
