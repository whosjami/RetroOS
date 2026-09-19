.syntax unified
.section .rodata.image, "a", %progbits
.global app_image
.extern APP_CHECKSUM

.equ APP_MAGIC, 0x4134394e
.equ APP_ENTRY, 0x80003040

app_image:
    .long APP_MAGIC
    .long 1
    .long APP_ENTRY
    .long app_payload_end - app_payload
    .long APP_CHECKSUM
    .long 0
    .long 0
    .long 0
app_payload:
    .incbin "app.bin"
app_payload_end:
