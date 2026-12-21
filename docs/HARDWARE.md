# N94 hardware notes

These notes describe the Apple iPhone 4S (N94AP / iPhone4,1). They are
experimental and should not be assumed to apply to other Apple A5 devices.

The addresses and hardware observations below originate from project
DeviceTree analysis and historical project notes. They are not a substitute
for independent validation against the current release on physical hardware.

| Block | Physical address | Current validation status |
| --- | ---: | --- |
| DRAM | `0x80000000` | DeviceTree configuration; physical boot not verified for this release |
| PL310 L2 controller | `0x0e000000` | Historical handoff note; current behavior unverified |
| OTG PHY | `0x36000000` | Historical read-only probe note |
| DWC2 device core | `0x36100000` | Historical gadget testing reported; current build unverified |
| USB complex | `0x3f108000` | DeviceTree translation |
| SPI1 | `0x32100000` | DeviceTree translation; touchscreen not enabled |
| Apple AIC | `0x3f200000` | Experimental N94-specific implementation; hardware behavior unverified |
| N94 timebase | `0x3f103020` | Experimental driver; hardware behavior unverified |

## Interrupt controller

The kernel tree contains an experimental N94-specific Apple AIC implementation.
It is separate from the standard Apple AIC driver used by newer SoCs.

Register offsets, event semantics, interrupt routing, and timer delivery
must be validated on physical N94 hardware before this implementation can
be considered reliable.

## Timer

The kernel tree contains an experimental N94 timebase and clockevent driver.
It includes multiple interrupt-handling paths and a polling fallback.

The actual hardware interrupt delivery path has not been independently
verified for this release. Comments and configuration help text should not
be treated as proof of working hardware behavior.

## USB

The DeviceTree describes a Synopsys DWC2 peripheral controller and an N94
USB PHY. The generic DWC2 driver is enabled in the kernel configuration.

The PHY integration, clocks, resets, interrupt routing, and gadget operation
remain unverified for the current release artifacts.

Historical project notes report a Synopsys ID of `0x4f54272a`, eight
endpoints, and dedicated FIFOs. These observations are retained as
historical information, not current release test results.

## Framebuffer

The DeviceTree contains a simple-framebuffer node. Its address is a
placeholder intended to be replaced by the boot stage with an inherited
framebuffer address.

The placeholder is not a valid framebuffer address by itself. Display output
has not been verified for the current release.

## Touchscreen

Historical DeviceTree analysis identifies an SPI1 child named
`multi-touch,n94`. Touchscreen support is not enabled. Protocol behavior,
firmware requirements, interrupt handling, and calibration remain unresolved.
