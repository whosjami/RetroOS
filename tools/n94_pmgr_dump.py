#!/usr/bin/env python3
"""Decode the legacy A5 PMGR device-clocks table from an Apple DeviceTree."""

import argparse
import struct


def c_string(value):
    return value.split(b"\0", 1)[0].decode("ascii", "replace")


def walk_node(blob, offset, parent=""):
    prop_count, child_count = struct.unpack_from("<II", blob, offset)
    offset += 8
    props = {}
    for _ in range(prop_count):
        name = c_string(blob[offset:offset + 32])
        length_flags = struct.unpack_from("<I", blob, offset + 32)[0]
        length = length_flags & 0x00FFFFFF
        offset += 36
        props[name] = blob[offset:offset + length]
        offset += (length + 3) & ~3

    name = c_string(props.get("name", b"?"))
    path = f"{parent}/{name}"
    yield path, props
    for _ in range(child_count):
        child_end = offset
        for item in walk_node(blob, offset, path):
            if isinstance(item, int):
                child_end = item
            else:
                yield item
        offset = child_end
    yield offset


def nodes(blob):
    for item in walk_node(blob, 0):
        if not isinstance(item, int):
            yield item


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("device_tree")
    parser.add_argument("--id", type=lambda value: int(value, 0))
    args = parser.parse_args()

    with open(args.device_tree, "rb") as source:
        blob = source.read()

    for path, props in nodes(blob):
        if path != "/device-tree/arm-io/pmgr":
            continue

        table = props["device-clocks"]
        record_size = 36
        if len(table) % record_size:
            raise SystemExit(f"unexpected device-clocks length: {len(table)}")

        print(f"{path}: {len(table) // record_size} records")
        print(" id flg     a     b     c idx map         d         e name")
        for offset in range(0, len(table), record_size):
            record = table[offset:offset + record_size]
            word0, word1, word2, word3, word4 = struct.unpack_from("<5I", record)
            flags = word0 & 0xff
            a = (word0 >> 8) & 0xffff
            clock_id = word0 >> 24
            c = word2 & 0xffff
            index = (word2 >> 16) & 0xff
            mapping = word2 >> 24
            name = c_string(record[20:36])
            if args.id is not None and clock_id != args.id:
                continue
            print(f"{clock_id:02x}  {flags:02x} {a:04x} {word1:08x} {c:04x}"
                  f"  {index:02x}  {mapping:02x} {word3:08x} {word4:08x} {name}")
        return

    raise SystemExit("PMGR node not found")


if __name__ == "__main__":
    main()
