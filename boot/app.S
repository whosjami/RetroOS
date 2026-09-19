.syntax unified
.arm
.section .text.start, "ax", %progbits

.equ PRIVATE_STACK_TOP, 0x8000e000
.equ APP_MAGIC,         0x4134394e  /* "N94A" */
.equ APP_RETURN,        0x21505041  /* "APP!" */
.equ APP_MARKER,        0x80000f10

/* ARMv7-A VBAR requires a 32-byte-aligned eight-entry vector table. */
.balign 32
.global vector_table
vector_table:
    b       stage_entry            /* reset-style entry */
    b       unexpected_exception   /* undefined */
    b       svc_handler            /* SVC */
    b       unexpected_exception   /* prefetch abort */
    b       unexpected_exception   /* data abort */
    b       unexpected_exception   /* reserved */
    b       unexpected_exception   /* IRQ */
    b       unexpected_exception   /* FIQ */

.global _start
.type _start, %function
_start:
stage_entry:
    /* Preserve the firmware caller before taking ownership of CPU context. */
    push    {r4-r11, r12, lr}
    mov     r11, sp
    mov     r4, r0                 /* validated image header */
    mrs     r9, cpsr
    cpsid   if
    mrc     p15, 0, r10, c12, c0, 0

    movw    sp, #:lower16:PRIVATE_STACK_TOP
    movt    sp, #:upper16:PRIVATE_STACK_TOP

    /* Confirm the hand-off contract before installing our own vectors. */
    ldr     r0, [r4]
    movw    r1, #:lower16:APP_MAGIC
    movt    r1, #:upper16:APP_MAGIC
    cmp     r0, r1
    bne     stage_fail

    adr     r0, vector_table
    mcr     p15, 0, r0, c12, c0, 0
    dsb     sy
    isb     sy

    movw    r0, #:lower16:APP_MARKER
    movt    r0, #:upper16:APP_MARKER
    mov     r1, #0
    str     r1, [r0]
    dsb     sy
    svc     #0xa5

    ldr     r0, [r0]
    movw    r1, #:lower16:APP_RETURN
    movt    r1, #:upper16:APP_RETURN
    cmp     r0, r1
    bne     stage_fail
    mov     r5, #0
    b       stage_restore

stage_fail:
    mov     r5, #1

stage_restore:
    mcr     p15, 0, r10, c12, c0, 0
    dsb     sy
    isb     sy
    mov     sp, r11
    msr     cpsr_c, r9
    cmp     r5, #0
    bne     stage_return_fail

    /* iBEC-2261.30.37 printf, discovered from the recovery string xref. */
    adr     r0, stage_ok_message
    movw    r3, #0x2ac9
    movt    r3, #0x9ff3
    blx     r3
    movw    r0, #:lower16:APP_RETURN
    movt    r0, #:upper16:APP_RETURN
    b       stage_return

stage_return_fail:
    mov     r0, #0
stage_return:
    pop     {r4-r11, r12, pc}
.size _start, . - _start

.type svc_handler, %function
svc_handler:
    movw    r0, #:lower16:APP_MARKER
    movt    r0, #:upper16:APP_MARKER
    movw    r1, #:lower16:APP_RETURN
    movt    r1, #:upper16:APP_RETURN
    str     r1, [r0]
    dsb     sy
    movs    pc, lr
.size svc_handler, . - svc_handler

.type unexpected_exception, %function
unexpected_exception:
    movw    r0, #:lower16:APP_MARKER
    movt    r0, #:upper16:APP_MARKER
    movw    r1, #0x4146
    movt    r1, #0x544c            /* "FAIL" */
    str     r1, [r0]
    dsb     sy
    b       .
.size unexpected_exception, . - unexpected_exception

.balign 4
stage_ok_message:
    .asciz  "N94BOOT: stage3 VBAR/SVC OK\n"
