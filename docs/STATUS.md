# Current status

RetroOS is an experimental Linux 6.6 bring-up project targeting the
Apple iPhone 4S (iPhone4,1 / N94AP).

## Current software build

The repository contains:

- Linux 6.6 ARM kernel source and N94-specific changes.
- N94AP DeviceTree.
- Minimal statically linked ARM initramfs.
- Experimental ARM boot-stage binaries.
- Image packaging and manifest verification tools.

The current release artifacts have passed the packaging checks for image
headers, checksums, embedded components, and corruption rejection.

**Physical hardware status: NOT VERIFIED for this release.**

The current build has not been independently demonstrated booting on a
physical iPhone 4S. Successful compilation and packaging do not establish
that the kernel, interrupt controller, timer, framebuffer, or peripherals
work on the device.

## Historical project reports

Earlier project documentation reports successful Linux boot, USB gadget
operation, networking, SSH, and graphical userspace experiments on physical
N94 hardware.

Those reports are retained as historical project information. They have not
been independently reproduced or verified against the current release
artifacts. They should not be interpreted as a guarantee that these features
work in this build.

## Known limitations and unresolved work

- No independently verified end-to-end boot procedure for this release.
- N94 interrupt-controller register behavior is not independently verified.
- Timer interrupt delivery paths require physical validation.
- Framebuffer memory is inherited rather than initialized from reset.
- USB PHY, clock, reset, and DWC2 integration require hardware validation.
- No touchscreen, Wi-Fi, audio, or GPU acceleration.
- No NAND controller or flash translation layer.
- No persistent on-device root filesystem.
- No verified device-only boot process.
