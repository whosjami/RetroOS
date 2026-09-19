#!/usr/bin/env python3
"""Rebuild and verify the RAM bundle from an already-built Linux zImage.

No device access or Apple firmware inputs. Run after building Linux.
"""
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BOOT = ROOT / "boot"
LINUX = ROOT / "work/linux-6.6"
LLVM = Path(os.environ.get("N94_LLVM", "/opt/homebrew/opt/llvm/bin"))
LD = os.environ.get("N94_LD", "/opt/homebrew/bin/ld.lld")


def run(*args):
    subprocess.run([str(a) for a in args], cwd=BOOT, check=True)


def build(name, symbol=None, payload=None):
    run(LLVM / "clang", "--target=armv7-none-eabi", "-c",
        name + ".S", "-o", name + ".o")
    args = [LD, "-T", name + ".ld", name + ".o", "-o", name + ".elf"]
    if symbol:
        args += ["--defsym", f"{symbol}={sum(payload) & 0xffffffff}"]
    run(*args)
    run(LLVM / "llvm-objcopy", "-O", "binary", name + ".elf", name + ".bin")
    return (BOOT / (name + ".bin")).read_bytes()


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify(bundle, stage, app, kernel, dtb, zimage):
    h = struct.unpack_from("<8I", bundle, 0x1000)
    require(h[:4] == (0x4234394e, 1, 0x80002000, 0x80002000), "N94B header")
    require(0 < h[4] <= 0x1000 and h[4] == len(stage), "stage size")
    require(h[5] == sum(stage) & 0xffffffff, "stage checksum")
    require(bundle[0x1020:0x1020 + h[4]] == stage, "embedded stage")
    require(h[7] == len(app) and 0 < h[7] <= 0x2000, "app size")
    require(bundle[0x1000 + h[6]:0x1000 + h[6] + h[7]] == app, "embedded app")
    require(bundle[0x10000:0x10000 + len(kernel)] == kernel, "embedded kernel")
    dtb_offset = (0x10000 + len(kernel) + 31) & ~31
    require(bundle[dtb_offset:dtb_offset + len(dtb)] == dtb, "embedded DTB")
    padding = bundle[dtb_offset + len(dtb):]
    require(len(padding) == (-len(dtb) & 3), "bundle alignment padding")
    k = struct.unpack_from("<8I", kernel)
    require(k[:3] == (0x4b34394e, 1, 0x84000020), "N94K header")
    require(0 < k[3] <= 0x3f00000 and k[3] == len(zimage), "kernel size")
    require(kernel[32:] == zimage and k[4] == sum(zimage) & 0xffffffff,
            "kernel payload/checksum")
    require(struct.unpack_from(">2I", dtb) == (0xd00dfeed, len(dtb)), "DTB header")
    require(dtb.count(bytes.fromhex("dec0adde")) == 1, "unique framebuffer sentinel")


def main():
    zimage = (LINUX / "arch/arm/boot/zImage").read_bytes()
    app_payload = build("app")
    app = build("app_image", "APP_CHECKSUM", app_payload)
    stage = build("stage2")
    run(LINUX / "scripts/dtc/dtc", "-I", "dts", "-O", "dtb",
        "-o", "n94-linux.dtb", "n94-linux.dts")
    dtb = (BOOT / "n94-linux.dtb").read_bytes()
    kernel = build("kernel_image", "KERNEL_CHECKSUM", zimage)
    bundle = build("bootloader", "STAGE_CHECKSUM", stage)
    verify(bundle, stage, app, kernel, dtb, zimage)
    # A damaged stage or kernel must not pass the same verification path.
    for offset in (0x1020, 0x10020):
        damaged = bytearray(bundle)
        damaged[offset] ^= 1
        try:
            verify(damaged, stage, app, kernel, dtb, zimage)
        except ValueError:
            pass
        else:
            raise ValueError("corruption test was accepted")
    paths = [LINUX / ".config", LINUX / "arch/arm/boot/zImage"]
    paths += [BOOT / n for n in ("stage2.bin", "app_image.bin", "n94-linux.dtb",
                                "kernel_image.bin", "bootloader.bin")]
    manifest = {
        "source_head": subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip(),
        "source_status": subprocess.check_output(
            ["git", "status", "--short"], cwd=ROOT, text=True).splitlines(),
        "verification": "headers, checksums, embedded bytes, corruption rejection passed",
        "hardware_tested": False,
        "files": {str(p.relative_to(ROOT)): {
            "size": p.stat().st_size,
            "sha256": hashlib.sha256(p.read_bytes()).hexdigest(),
        } for p in paths},
    }
    (BOOT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
