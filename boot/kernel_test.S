.syntax unified
.arm
.section .text.start, "ax", %progbits
.global _start
.type _start, %function

.equ N94K_MAGIC,  0x4b34394e
.equ KERNEL_RETURN, 0x2146464f  /* "OFF!" */

/* Linux ARM DT boot ABI: r0=0, r1=0xffffffff, r2=boot-data/FDT pointer. */
_start:
    cmp     r0, #0
    bne     abi_fail
    mvn     r3, #0
    cmp     r1, r3
    bne     abi_fail
    ldr     r1, [r2]
    movw    r3, #:lower16:N94K_MAGIC
    movt    r3, #:upper16:N94K_MAGIC
    cmp     r1, r3
    bne     abi_fail

    /*
     * The probe and its caller are identity-mapped.  Preserve the firmware
     * state in registers, clean+invalidate every data/unified cache by
     * set/way, then briefly enter the Linux ARM handoff state.  No data-memory
     * access is made while translation and caches are disabled.
     */
    mrs     r8, cpsr
    cpsid   if
    mrc     p15, 0, r9, c1, c0, 0

    mrc     p15, 1, r0, c0, c0, 1      /* CLIDR */
    ands    r3, r0, #0x07000000
    mov     r3, r3, lsr #24             /* number of cache levels */
    beq     cache_done
    mov     r10, #0                     /* cache level */
cache_level:
    add     r2, r10, r10, lsl #1       /* level * 3 */
    mov     r1, r0, lsr r2
    and     r1, r1, #7                  /* cache type */
    cmp     r1, #2                      /* data or unified present? */
    blt     cache_next
    mov     r12, r10, lsl #1
    mcr     p15, 2, r12, c0, c0, 0     /* CSSELR */
    isb     sy
    mrc     p15, 1, r1, c0, c0, 0      /* CCSIDR */
    and     r2, r1, #7
    add     r2, r2, #4                  /* log2(line bytes) */
    ubfx    r4, r1, #3, #10             /* max way */
    clz     r5, r4                      /* way field shift */
    ubfx    r6, r1, #13, #15            /* max set */
cache_way:
    mov     r7, r6
cache_set:
    mov     r11, r10, lsl #1
    orr     r11, r11, r4, lsl r5
    orr     r11, r11, r7, lsl r2
    mcr     p15, 0, r11, c7, c14, 2    /* DCCISW */
    subs    r7, r7, #1
    bge     cache_set
    subs    r4, r4, #1
    bge     cache_way
cache_next:
    add     r10, r10, #1
    cmp     r10, r3
    blo     cache_level
cache_done:
    mov     r0, #0
    mcr     p15, 2, r0, c0, c0, 0      /* restore CSSELR */
    dsb     sy
    mcr     p15, 0, r0, c7, c5, 0      /* invalidate I-cache */
    mcr     p15, 0, r0, c7, c5, 6      /* invalidate branch predictor */
    dsb     sy
    isb     sy

    bic     r2, r9, #1                  /* MMU off */
    bic     r2, r2, #4                  /* D-cache off */
    bic     r2, r2, #0x1000             /* I-cache off */
    dsb     sy
    mcr     p15, 0, r2, c1, c0, 0
    isb     sy
    mrc     p15, 0, r1, c1, c0, 0
    tst     r1, #1
    bne     handoff_fail
    tst     r1, #4
    bne     handoff_fail
    tst     r1, #0x1000
    bne     handoff_fail
    movw    r0, #:lower16:KERNEL_RETURN
    movt    r0, #:upper16:KERNEL_RETURN
    b       restore_firmware
handoff_fail:
    mov     r0, #0
restore_firmware:
    mcr     p15, 0, r9, c1, c0, 0
    isb     sy
    msr     cpsr_c, r8
    bx      lr

abi_fail:
    mov     r0, #0
    bx      lr
.size _start, . - _start
