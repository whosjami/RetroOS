# Current status

The project has booted Linux 6.6 on a physical iPhone 4S N94AP and reached an
Alpine ARMv7 PID 1. The tested kernel provides a simple framebuffer console,
an N94 clocksource/clockevent implementation, Apple AIC interrupt delivery for
the USB path, and a Synopsys DWC2 gadget controller.

The most complete verified userspace configured a composite USB gadget with
CDC ACM and CDC ECM. The host enumerated both functions, the phone configured
an IPv4 address on `usb0`, and a Dropbear SSH session completed after the N94
kernel initialized its CRNG through jitterentropy.

Xorg using the fbdev driver and an XFCE userspace have also started from an
initramfs. Rendering is software-only. Touch input is not available, and the
large graphical initramfs is unsuitable for the current top-of-RAM loader.

## Known technical debt

- Several early diagnostics depend on state inherited from Apple's boot
  environment.
- The clockevent implementation uses polling and needs replacement with a
  fully understood hardware timer interrupt path.
- The framebuffer is inherited rather than initialized from reset.
- There is no NAND controller or FTL driver, so Linux cannot use an on-device
  root filesystem.
- Touch, Wi-Fi, audio, power management, battery reporting, and charging are
  not implemented.
- The verified boot path is volatile and host-assisted. Persistent or
  device-only boot work is deliberately outside this publication snapshot.
