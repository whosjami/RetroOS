# RetroOS — iPhone 4S Linux

Experimental Linux 6.6 bring-up project targeting the Apple iPhone 4S.

**Target hardware**
- Device: iPhone 4S
- Identifier: iPhone4,1 / N94AP
- SoC: Apple A5 (S5L8940X)
- Architecture: ARMv7

## Current build status

The project currently includes:

- Linux 6.6 ARM kernel build
- N94AP device tree
- Minimal static PID 1 initramfs
- ARM boot-stage binaries
- N94 image packaging tool
- Build manifest and checksum verification

The release packer successfully verifies image headers, checksums,
embedded components, and corruption rejection.

**Hardware testing: NOT VERIFIED.**

This build has not yet been demonstrated booting on a physical iPhone 4S.

## Current limitations

- No verified end-to-end boot procedure
- No touchscreen support
- No Wi-Fi or audio support
- No GPU acceleration
- No persistent installation
- Minimal userspace only

## Repository layout

- `boot/` — boot stages, linker scripts, device tree, generated images
- `configs/` — kernel configuration
- `patches/` — Linux kernel patches
- `rootfs/minimal/` — minimal initramfs
- `rootfs/alpine/` — Alpine rootfs builder
- `tools/` — packaging and verification tools
- `docs/` — build and hardware documentation

## Building

See [docs/BUILD.md](docs/BUILD.md).

The build requires an ARM cross-compiler, Clang, LLD, LLVM tools,
device-tree compiler, Python 3, and Linux 6.6 source.

## Disclaimer

This is experimental research software. It is not a replacement for iOS
and is not currently an installable operating system.

No Apple firmware or proprietary boot components are included.

## License

GPL-2.0-only. See [LICENSE](LICENSE).
