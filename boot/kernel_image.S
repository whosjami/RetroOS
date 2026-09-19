.syntax unified
.section .rodata.image, "a", %progbits
.global kernel_image
.extern KERNEL_CHECKSUM

.equ N94K_MAGIC, 0x4b34394e
.equ KERNEL_ENTRY, 0x84000020

kernel_image:
    .long N94K_MAGIC
    .long 1
    .long KERNEL_ENTRY
    .long kernel_payload_end - kernel_payload
    .long KERNEL_CHECKSUM
    .long 0
    .long 0
    .long 0
kernel_payload:
    .incbin "../work/linux-6.6/arch/arm/boot/zImage"
kernel_payload_end:
