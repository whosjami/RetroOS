# N94 hardware notes

These addresses were derived from the N94 Apple DeviceTree and validated only
where stated. They should not be assumed to apply to other Apple A5 variants.

| Block | Physical address | Validation |
| --- | ---: | --- |
| DRAM | `0x80000000` | Linux booted with a 512 MiB window |
| PL310 L2 controller | `0x0e000000` | Used during Linux handoff |
| OTG PHY | `0x36000000` | Read-only register probe |
| DWC2 device core | `0x36100000` | Gadget mode and USB traffic |
| USB complex | `0x3f108000` | DeviceTree translation |
| SPI1 | `0x32100000` | DeviceTree translation; touch not enabled |

The USB core reported Synopsys ID `0x4f54272a`, eight endpoints, and dedicated
FIFOs. The DWC2 interrupt is delivered through Apple AIC source `0x0b` in the
tested configuration.

The touchscreen appears as the SPI1 child `multi-touch,n94`, using chip select
zero and an attention GPIO interrupt. Static DeviceTree calibration fields are
zero-filled, so the node remains disabled until the protocol, firmware, and
live calibration data are understood.
