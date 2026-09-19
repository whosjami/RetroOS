#!/usr/bin/env python3
import argparse
import struct


def text(value):
    return value.rstrip(b"\0").decode("ascii", "replace")


def words(value):
    return [f"0x{x:08x}" for x in struct.unpack(
        "<" + "I" * (len(value) // 4), value[:len(value) & ~3])]


def parse_node(blob, offset, parent="", matches=()):
    prop_count, child_count = struct.unpack_from("<II", blob, offset)
    offset += 8
    props = {}
    for _ in range(prop_count):
        name = text(blob[offset:offset + 32])
        length_flags = struct.unpack_from("<I", blob, offset + 32)[0]
        length = length_flags & 0x00FFFFFF
        offset += 36
        props[name] = blob[offset:offset + length]
        offset += (length + 3) & ~3

    name = text(props.get("name", b"?"))
    path = parent + "/" + name
    kind = text(props.get("device_type", b""))
    compatible = text(props.get("compatible", b"")).replace("\0", ",")
    haystack = f"{path} {kind} {compatible}".lower()
    interesting = (kind in {"timer", "wdt", "cpu", "perfcounter"} or
                   "timer" in name or "wdt" in name or "perfcounter" in name or
                   "timebase-frequency" in props or
                   any(match in haystack for match in matches))
    if interesting:
        print(f"{path} type={kind!r} compatible={compatible!r}")
        for key, value in props.items():
            if (key in {"reg", "ranges", "interrupts", "clock-frequency",
                        "timebase-frequency", "clock-gates", "clock-ids",
                        "clock-mask", "AAPL,phandle"} or
                    key.startswith("function-")):
                print(f"  {key}: {' '.join(words(value))}")

    for _ in range(child_count):
        offset = parse_node(blob, offset, path, matches)
    return offset


parser = argparse.ArgumentParser(description="Inspect an Apple flattened DeviceTree")
parser.add_argument("tree")
parser.add_argument("--match", action="append", default=[],
                    help="also print nodes whose path/type/compatible contains TEXT")
args = parser.parse_args()

with open(args.tree, "rb") as source:
    data = source.read()
parse_node(data, 0, matches=tuple(x.lower() for x in args.match))
