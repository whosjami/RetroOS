.syntax unified
.arm
.section .text.start, "ax", %progbits
.global _start
.type _start, %function
.extern STAGE_CHECKSUM

.equ HEADER_ADDR, 0x80001000
.equ LOAD_ADDR,   0x80002000
.equ APP_ADDR,    0x80003000
.equ KERNEL_ADDR, 0x84000000
.equ DTB_ADDR,    0x88000000
.equ MARKER_ADDR, 0x80000f00
.equ N94B_MAGIC,  0x4234394e

_start:
    push    {r4-r11, r12, lr}

    /* Clear any probe left by an earlier run; prevents false positives. */
    movw    r0, #0x0f79
    movt    r0, #0x9ff0
    movw    r1, #0x1a18
    movt    r1, #0x9ff4
    str     r0, [r1]
    str     r0, [r1, #0x10]
    dsb     sy

    movw    r4, #:lower16:HEADER_ADDR
    movt    r4, #:upper16:HEADER_ADDR
    ldr     r0, [r4, #0]
    movw    r1, #:lower16:N94B_MAGIC
    movt    r1, #:upper16:N94B_MAGIC
    cmp     r0, r1
    bne     fail
    ldr     r0, [r4, #4]
    cmp     r0, #1
    bne     fail

    ldr     r5, [r4, #8]         /* destination */
    ldr     r6, [r4, #12]        /* entry */
    ldr     r7, [r4, #16]        /* byte length */
    ldr     r8, [r4, #20]        /* additive checksum */
    movw    r0, #:lower16:LOAD_ADDR
    movt    r0, #:upper16:LOAD_ADDR
    cmp     r5, r0
    bne     fail
    cmp     r6, r0
    bne     fail
    cmp     r7, #0
    beq     fail
    cmp     r7, #0x1000
    bhi     fail

    add     r10, r4, #32         /* source immediately follows header */
    mov     r11, r10
    mov     r9, #0
    mov     r3, r7
sum_loop:
    ldrb    r0, [r11], #1
    add     r9, r9, r0
    subs    r3, r3, #1
    bne     sum_loop
    cmp     r9, r8
    bne     fail

    movw    r0, #:lower16:stage1_ok_message
    movt    r0, #:upper16:stage1_ok_message
    movw    r3, #0x2ac9
    movt    r3, #0x9ff3
    blx     r3

    mov     r0, r10
    mov     r1, r5
    mov     r3, r7
copy_loop:
    ldrb    r2, [r0], #1
    strb    r2, [r1], #1
    subs    r3, r3, #1
    bne     copy_loop

    /* Copy the bundled third-stage image; do not depend on iBEC loadaddr. */
    ldr     r0, [r4, #24]         /* app blob offset from image_header */
    ldr     r3, [r4, #28]         /* app blob byte length */
    cmp     r3, #0
    beq     fail
    cmp     r3, #0x2000
    bhi     fail
    add     r0, r4, r0
    movw    r1, #:lower16:APP_ADDR
    movt    r1, #:upper16:APP_ADDR
    mov     r11, r3
app_copy_loop:
    ldrb    r2, [r0], #1
    strb    r2, [r1], #1
    subs    r3, r3, #1
    bne     app_copy_loop

    /*
     * Keep the external payload in the same USB image.  iBEC may recycle or
     * clear an earlier download buffer when a second file is transferred, so
     * stage 1 publishes the bundled N94K image to its execution address.
     */
    movw    r0, #:lower16:bundled_kernel
    movt    r0, #:upper16:bundled_kernel
    movw    r2, #:lower16:bundled_kernel_end
    movt    r2, #:upper16:bundled_kernel_end
    sub     r3, r2, r0
    movw    r1, #:lower16:KERNEL_ADDR
    movt    r1, #:upper16:KERNEL_ADDR
kernel_copy_loop:
    ldrb    r2, [r0], #1
    strb    r2, [r1], #1
    subs    r3, r3, #1
    bne     kernel_copy_loop

    /* Publish the minimal Linux FDT at a non-overlapping RAM address. */
    movw    r0, #:lower16:bundled_dtb
    movt    r0, #:upper16:bundled_dtb
    movw    r2, #:lower16:bundled_dtb_end
    movt    r2, #:upper16:bundled_dtb_end
    sub     r3, r2, r0
    movw    r1, #:lower16:DTB_ADDR
    movt    r1, #:upper16:DTB_ADDR
dtb_copy_loop:
    ldrb    r2, [r0], #1
    strb    r2, [r1], #1
    subs    r3, r3, #1
    bne     dtb_copy_loop

    bic     r0, r5, #31
    add     r1, r5, r7
    add     r1, r1, #31
    bic     r1, r1, #31
cache_loop:
    mcr     p15, 0, r0, c7, c10, 1   /* clean D-cache line to PoC */
    add     r0, r0, #32
    cmp     r0, r1
    blo     cache_loop
    dsb     sy
    mcr     p15, 0, r0, c7, c5, 0    /* invalidate entire I-cache */
    dsb     sy
    isb     sy

    /* Publish the copied app header/payload to memory as well. */
    movw    r0, #:lower16:APP_ADDR
    movt    r0, #:upper16:APP_ADDR
    add     r1, r0, r11
    add     r1, r1, #31
    bic     r1, r1, #31
app_cache_loop:
    mcr     p15, 0, r0, c7, c10, 1
    add     r0, r0, #32
    cmp     r0, r1
    blo     app_cache_loop
    dsb     sy
    mcr     p15, 0, r0, c7, c5, 0
    dsb     sy
    isb     sy

    mov     r0, r4                /* boot image header for stage 2 */
    blx     r6
    movw    r1, #0x344f
    movt    r1, #0x4e39
    cmp     r0, r1
    bne     fail
    movw    r2, #:lower16:MARKER_ADDR
    movt    r2, #:upper16:MARKER_ADDR
    ldr     r0, [r2]
    movw    r1, #0x4732
    movt    r1, #0x5354
    cmp     r0, r1
    bne     fail

    mov     r0, #0
    b       out

fail:
    mov     r0, #1
out:
    pop     {r4-r11, r12, pc}

.balign 4
stage1_ok_message:
    .asciz  "N94BOOT: stage1 checksum OK\n"

.org 0x1000
.balign 4
image_header:
    .long N94B_MAGIC
    .long 1
    .long LOAD_ADDR
    .long LOAD_ADDR
    .long stage2_end - stage2_image
    .long STAGE_CHECKSUM
    .long bundled_app - image_header
    .long bundled_app_end - bundled_app
stage2_image:
    .incbin "stage2.bin"
stage2_end:
.balign 32
bundled_app:
    .incbin "app_image.bin"
bundled_app_end:
.org 0x10000
.balign 32
bundled_kernel:
    .incbin "kernel_image.bin"
bundled_kernel_end:
.balign 32
bundled_dtb:
    .incbin "n94-linux.dtb"
bundled_dtb_end:

.size _start, . - _start
