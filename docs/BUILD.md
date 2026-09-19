# Build guide

## Prerequisites

- An ARMv7 Linux cross compiler suitable for Linux 6.6.
- LLVM tools for assembling the small bare-metal ARM stages.
- Python 3.
- Device Tree Compiler, normally built with the kernel.
- An Alpine ARMv7 build environment or VM when building the graphical rootfs.

## Directory layout

The tools expect this repository layout:

```text
n94linux/
  boot/
  rootfs/
  tools/
  work/
    linux-6.6/
    n94-rootfs/
```

`work/` and `build/` are ignored. Do not put redistributable source changes
only in those directories.

## Kernel

```sh
tar -xf linux-6.6.tar.xz -C work
patch -d work/linux-6.6 -p1 < patches/linux-6.6-n94.patch
cp configs/n94.config work/linux-6.6/.config
make -C work/linux-6.6 olddefconfig
make -C work/linux-6.6 -j4 zImage
```

Set `ARCH=arm` and `CROSS_COMPILE` as required by the selected toolchain. The
checked-in configuration references the Alpine archive at
`work/n94-rootfs/n94-alpine-xfce.cpio.gz`. For a small diagnostic image, build
`rootfs/minimal/init.c` as a static ARM EABI executable and change
`CONFIG_INITRAMFS_SOURCE` to `rootfs/minimal/initramfs.list` using a path that
is valid from the kernel build directory.

## Boot bundle

`tools/n94_pack.py` validates stage and kernel checksums, the embedded bytes,
the DTB header, and the unique framebuffer sentinel. It also performs negative
corruption tests before emitting a manifest.

The packer requires a built `work/linux-6.6/arch/arm/boot/zImage`. Generated
objects and images belong under `build/` and must not be committed.

## Apple components

No Apple boot component is provided. If a local experiment requires iBSS,
iBEC, or a DeviceTree extracted from Apple firmware, obtain it from a lawful
source and keep it in an ignored local directory. Never attach those files to
issues or commits.
