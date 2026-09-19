.syntax unified
.arm

.equ PRIVATE_STACK_TOP, 0x8000f000
.equ REBOOT_SLOT,       0x9ff41a18
.equ ORIGINAL_REBOOT,   0x9ff00f79
.equ APP_BASE,          0x80003000
.equ APP_ENTRY,         0x80003040
.equ APP_MAGIC,         0x4134394e  /* "N94A" */
.equ APP_RETURN,        0x21505041  /* "APP!" */
.equ APP_MARKER,        0x80000f10
.equ BUNDLE_HEADER,     0x80001000
.equ STG2_MAGIC,        0x53544732  /* "STG2" */
.equ SVC_MAGIC,         0x21435653  /* "SVC!" */

.section .text.start, "ax", %progbits
.global _start
.type _start, %function
_start:
    /* Save iBEC's ABI state on its stack before switching to our own. */
    push    {r4-r11, r12, lr}
    mov     r11, sp
    mrs     r8, cpsr
    cpsid   if

    movw    sp, #:lower16:PRIVATE_STACK_TOP
    movt    sp, #:upper16:PRIVATE_STACK_TOP

    /* Minimal crt0: clear our NOLOAD .bss. */
    movw    r0, #:lower16:__bss_start
    movt    r0, #:upper16:__bss_start
    movw    r1, #:lower16:__bss_end
    movt    r1, #:upper16:__bss_end
    mov     r2, #0
1:
    cmp     r0, r1
    strlo   r2, [r0], #4
    blo     1b

    movw    r4, #:lower16:stage_status
    movt    r4, #:upper16:stage_status
    movw    r0, #0x4732
    movt    r0, #0x5354
    str     r0, [r4, #0]          /* STG2 */
    movw    r3, #0x0f00
    movt    r3, #0x8000
    str     r0, [r3]              /* first-stage compatibility marker */

    /* Save iBEC VBAR, install ours, and deliberately exercise SVC. */
    mrc     p15, 0, r10, c12, c0, 0
    movw    r0, #:lower16:vector_table
    movt    r0, #:upper16:vector_table
    mcr     p15, 0, r0, c12, c0, 0
    dsb     sy
    isb     sy
    svc     #0x94

    ldr     r0, [r4, #4]
    movw    r1, #0x5653
    movt    r1, #0x2143
    cmp     r0, r1
    bne     test_failed

    mov     r7, #1
    b       restore_ibec

test_failed:
    mov     r7, #0

restore_ibec:
    mcr     p15, 0, r10, c12, c0, 0
    dsb     sy
    isb     sy
    mov     sp, r11
    msr     cpsr_c, r8
    cmp     r7, #1
    bne     stage_failed

    movw    r0, #:lower16:stage2_ok_message
    movt    r0, #:upper16:stage2_ok_message
    bl      ibec_printf

    /* Chainload immediately, before iBEC can reuse the app RAM. */
    bl      boot_app_handler
    mov     r5, r0                /* 0 means complete app success */
    mov     r1, r5
    movw    r0, #:lower16:stage3_result_message
    movt    r0, #:upper16:stage3_result_message
    bl      ibec_printf

    /* Capture the active first-level translations before any MMU hand-off. */
    bl      print_mmu_map

    /*
     * Run the externally uploaded N94K image during the same `go` command.
     * iBEC rebuilds parts of its command dispatch state after each command,
     * so the primary boot path must not depend on a later hook invocation.
     */
    bl      boot_kernel_image

    /* Install the resident USB command shell; failed boot keeps reboot no-op. */
    movw    r1, #:lower16:REBOOT_SLOT
    movt    r1, #:upper16:REBOOT_SLOT
    movw    r0, #:lower16:console_handler
    movt    r0, #:upper16:console_handler
    str     r0, [r1]
    str     r0, [r1, #0x10]
    dsb     sy
    cmp     r5, #0
    beq     stage_success
    movw    r0, #:lower16:probe_handler
    movt    r0, #:upper16:probe_handler
    str     r0, [r1]
    dsb     sy

stage_success:
    movw    r0, #0x344f
    movt    r0, #0x4e39           /* stage returned: "N94O" */
    pop     {r4-r11, r12, pc}

stage_failed:
    mov     r0, #0
    pop     {r4-r11, r12, pc}
.size _start, . - _start

/* ARMv7-A VBAR points at eight 32-bit instructions, aligned to 32 bytes. */
.section .vectors, "ax", %progbits
.balign 32
.global vector_table
vector_table:
    b       unexpected_exception  /* reset */
    b       unexpected_exception  /* undefined */
    b       svc_handler           /* SVC */
    b       unexpected_exception  /* prefetch abort */
    b       unexpected_exception  /* data abort */
    b       unexpected_exception  /* reserved */
    b       unexpected_exception  /* IRQ */
    b       unexpected_exception  /* FIQ */

.type svc_handler, %function
svc_handler:
    movw    r0, #:lower16:stage_status
    movt    r0, #:upper16:stage_status
    movw    r1, #0x5653
    movt    r1, #0x2143
    str     r1, [r0, #4]
    dsb     sy
    movs    pc, lr
.size svc_handler, . - svc_handler

.type unexpected_exception, %function
unexpected_exception:
    movw    r0, #:lower16:stage_status
    movt    r0, #:upper16:stage_status
    movw    r1, #0x4146
    movt    r1, #0x544c           /* "FAIL" */
    str     r1, [r0, #8]
    dsb     sy
    b       .
.size unexpected_exception, . - unexpected_exception

/* iBEC command handler ABI: r0=argc, r1=argv; return 0 in r0. */
.section .text, "ax", %progbits
.balign 4
.global probe_handler
.type probe_handler, %function
probe_handler:
    movw    r1, #:lower16:stage_status
    movt    r1, #:upper16:stage_status
    movw    r2, #0x4f4e
    movt    r2, #0x504f           /* "NOOP" */
    str     r2, [r1, #12]
    dsb     sy
    mov     r0, #0
    bx      lr
.size probe_handler, . - probe_handler

/* Resident shell reached through `reboot ...` or `reset ...`. */
.balign 4
.global console_handler
.type console_handler, %function
console_handler:
    push    {r4-r11, r12, lr}
    mov     r4, r0                 /* argc */
    mov     r5, r1                 /* cmd_arg_t argv[] */

    cmp     r4, #2
    blo     console_help
    ldr     r6, [r5, #36]          /* argv[1].string */

    mov     r0, r6
    movw    r1, #:lower16:command_status
    movt    r1, #:upper16:command_status
    bl      string_equal
    cmp     r0, #1
    beq     console_status

    mov     r0, r6
    movw    r1, #:lower16:command_peek
    movt    r1, #:upper16:command_peek
    bl      string_equal
    cmp     r0, #1
    beq     console_peek

    mov     r0, r6
    movw    r1, #:lower16:command_app
    movt    r1, #:upper16:command_app
    bl      string_equal
    cmp     r0, #1
    beq     console_app

    mov     r0, r6
    movw    r1, #:lower16:command_boot
    movt    r1, #:upper16:command_boot
    bl      string_equal
    cmp     r0, #1
    beq     console_boot

    mov     r0, r6
    movw    r1, #:lower16:command_regs
    movt    r1, #:upper16:command_regs
    bl      string_equal
    cmp     r0, #1
    beq     console_regs

    mov     r0, r6
    movw    r1, #:lower16:command_ios
    movt    r1, #:upper16:command_ios
    bl      string_equal
    cmp     r0, #1
    beq     console_ios

console_help:
    movw    r0, #:lower16:console_help_message
    movt    r0, #:upper16:console_help_message
    bl      ibec_printf
    b       console_done

console_status:
    movw    r6, #:lower16:stage_status
    movt    r6, #:upper16:stage_status
    ldr     r1, [r6, #0]
    ldr     r2, [r6, #4]
    movw    r0, #:lower16:APP_MARKER
    movt    r0, #:upper16:APP_MARKER
    ldr     r3, [r0]
    movw    r0, #:lower16:console_status_message
    movt    r0, #:upper16:console_status_message
    bl      ibec_printf
    ldr     r1, [r6, #16]
    ldr     r2, [r6, #20]
    movw    r0, #:lower16:console_checksum_message
    movt    r0, #:upper16:console_checksum_message
    bl      ibec_printf
    b       console_done

console_peek:
    cmp     r4, #3
    blo     console_help
    ldr     r6, [r5, #44]          /* argv[2].uinteger */
    tst     r6, #3
    bne     console_denied
    movw    r0, #0x0000
    movt    r0, #0x8000
    cmp     r6, r0
    blo     console_denied
    movw    r0, #0x0000
    movt    r0, #0x8001
    cmp     r6, r0
    bhs     console_denied
    ldr     r2, [r6]
    mov     r1, r6
    movw    r0, #:lower16:console_peek_message
    movt    r0, #:upper16:console_peek_message
    bl      ibec_printf
    b       console_done

console_denied:
    movw    r0, #:lower16:console_denied_message
    movt    r0, #:upper16:console_denied_message
    bl      ibec_printf
    b       console_done

console_app:
    bl      boot_app_handler
    mov     r1, r0
    movw    r0, #:lower16:console_app_message
    movt    r0, #:upper16:console_app_message
    bl      ibec_printf
    b       console_done

console_boot:
    bl      boot_kernel_image
    b       console_done

console_regs:
    mrc     p15, 0, r1, c1, c0, 0  /* SCTLR */
    mrc     p15, 0, r2, c2, c0, 0  /* TTBR0 */
    mrc     p15, 0, r3, c2, c0, 1  /* TTBR1 */
    movw    r0, #:lower16:console_regs_message1
    movt    r0, #:upper16:console_regs_message1
    bl      ibec_printf
    mrc     p15, 0, r1, c2, c0, 2  /* TTBCR */
    mrc     p15, 0, r2, c3, c0, 0  /* DACR */
    mrc     p15, 0, r3, c12, c0, 0 /* VBAR */
    movw    r0, #:lower16:console_regs_message2
    movt    r0, #:upper16:console_regs_message2
    bl      ibec_printf
    b       console_done

console_ios:
    movw    r0, #:lower16:console_ios_message
    movt    r0, #:upper16:console_ios_message
    bl      ibec_printf
    mov     r0, r4
    mov     r1, r5
    movw    r3, #:lower16:ORIGINAL_REBOOT
    movt    r3, #:upper16:ORIGINAL_REBOOT
    blx     r3

console_done:
    mov     r0, #0
    pop     {r4-r11, r12, pc}
.size console_handler, . - console_handler

.type string_equal, %function
string_equal:
1:
    ldrb    r2, [r0], #1
    ldrb    r3, [r1], #1
    cmp     r2, r3
    bne     2f
    cmp     r2, #0
    bne     1b
    mov     r0, #1
    bx      lr
2:
    mov     r0, #0
    bx      lr
.size string_equal, . - string_equal

.type ibec_printf, %function
ibec_printf:
    movw    r12, #0x2ac9
    movt    r12, #0x9ff3
    bx      r12
.size ibec_printf, . - ibec_printf

/* Record and print selected ARMv7 short-descriptor L1 entries. */
.type print_mmu_map, %function
print_mmu_map:
    push    {r4-r8, lr}
    mrc     p15, 0, r4, c2, c0, 0
    movw    r5, #0xc000
    movt    r5, #0xffff
    and     r4, r4, r5             /* 16 KiB-aligned TTBR0 base */
    movw    r8, #:lower16:stage_status
    movt    r8, #:upper16:stage_status
    str     r4, [r8, #24]
    ldr     r0, [r4, #0]
    str     r0, [r8, #28]          /* VA 0x00000000 */
    movw    r5, #0x0800
    ldr     r0, [r4, r5, lsl #2]
    str     r0, [r8, #32]          /* VA 0x80000000 */
    movw    r5, #0x0840
    ldr     r0, [r4, r5, lsl #2]
    str     r0, [r8, #36]          /* VA 0x84000000 */
    movw    r5, #0x09ff
    ldr     r0, [r4, r5, lsl #2]
    str     r0, [r8, #40]          /* VA 0x9ff00000 */

    ldr     r1, [r8, #24]
    ldr     r2, [r8, #28]
    ldr     r3, [r8, #32]
    movw    r0, #:lower16:mmu_map_message1
    movt    r0, #:upper16:mmu_map_message1
    bl      ibec_printf
    movw    r8, #:lower16:stage_status
    movt    r8, #:upper16:stage_status
    ldr     r1, [r8, #36]
    ldr     r2, [r8, #40]
    movw    r0, #:lower16:mmu_map_message2
    movt    r0, #:upper16:mmu_map_message2
    bl      ibec_printf
    mov     r0, #0
    pop     {r4-r8, pc}
.size print_mmu_map, . - print_mmu_map

/* N94K image at 0x84000000: magic, version, entry, size, checksum, flags. */
.type boot_kernel_image, %function
boot_kernel_image:
    push    {r4-r10, lr}
    movw    r4, #0x0000
    movt    r4, #0x8400
    ldr     r1, [r4, #0]
    ldr     r2, [r4, #8]
    ldr     r3, [r4, #12]
    movw    r0, #:lower16:console_kernel_header_message
    movt    r0, #:upper16:console_kernel_header_message
    bl      ibec_printf
    ldr     r0, [r4, #0]
    movw    r1, #0x394e
    movt    r1, #0x4b34           /* "N94K" */
    cmp     r0, r1
    bne     kernel_invalid
    ldr     r0, [r4, #4]
    cmp     r0, #1
    bne     kernel_invalid
    ldr     r6, [r4, #8]
    movw    r0, #0x0020
    movt    r0, #0x8400
    cmp     r6, r0
    bne     kernel_invalid
    ldr     r7, [r4, #12]
    cmp     r7, #0
    beq     kernel_invalid
    movw    r0, #0x0000
    movt    r0, #0x03f0           /* 63 MiB; must end before DTB_ADDR */
    cmp     r7, r0
    bhi     kernel_invalid
    ldr     r8, [r4, #16]

    mov     r0, r6
    mov     r1, #0
    mov     r2, r7
kernel_sum:
    ldrb    r3, [r0], #1
    add     r1, r1, r3
    subs    r2, r2, #1
    bne     kernel_sum
    cmp     r1, r8
    bne     kernel_bad_checksum
    mov     r2, r8
    movw    r0, #:lower16:console_kernel_sum_message
    movt    r0, #:upper16:console_kernel_sum_message
    bl      ibec_printf

    bic     r0, r6, #31
    add     r1, r6, r7
    add     r1, r1, #31
    bic     r1, r1, #31
kernel_cache:
    mcr     p15, 0, r0, c7, c10, 1
    add     r0, r0, #32
    cmp     r0, r1
    blo     kernel_cache
    dsb     sy
    mcr     p15, 0, r0, c7, c5, 0
    dsb     sy
    isb     sy

    mov     r1, r6
    mov     r2, r7
    movw    r0, #:lower16:console_boot_message
    movt    r0, #:upper16:console_boot_message
    bl      ibec_printf

    /* Validate and flush the FDT copied by stage 1. */
    movw    r10, #0x0000
    movt    r10, #0x8800
    ldr     r0, [r10]
    movw    r1, #0x0dd0
    movt    r1, #0xedfe           /* FDT magic as a little-endian word */
    cmp     r0, r1
    bne     kernel_invalid
    ldr     r7, [r10, #4]
    rev     r7, r7                /* FDT total size is big-endian */
    cmp     r7, #0
    beq     kernel_invalid

    /* Patch the simple-framebuffer sentinel with iBEC's active buffer. */
    mov     r0, r10
    add     r3, r10, r7
    movw    r1, #0xc0de
    movt    r1, #0xdead           /* LE word for DT bytes de c0 ad de */
kernel_find_fb:
    cmp     r0, r3
    bhs     kernel_invalid
    ldr     r2, [r0]
    cmp     r2, r1
    beq     kernel_patch_fb
    add     r0, r0, #4
    b       kernel_find_fb
kernel_patch_fb:
    movw    r2, #0x8150
    movt    r2, #0x9ff4
    ldr     r2, [r2]
    cmp     r2, #0
    beq     kernel_invalid
    ldr     r2, [r2]
    rev     r2, r2
    str     r2, [r0]

    movw    r0, #0x0000
    movt    r0, #0x8800
    add     r1, r0, r7
    add     r1, r1, #31
    bic     r1, r1, #31
kernel_dtb_cache:
    mcr     p15, 0, r0, c7, c10, 1
    add     r0, r0, #32
    cmp     r0, r1
    blo     kernel_dtb_cache
    dsb     sy

    mov     r1, r10
    mov     r2, r7
    movw    r0, #:lower16:console_dtb_message
    movt    r0, #:upper16:console_dtb_message
    bl      ibec_printf

    /* Linux ARM DT boot ABI: r0=0, r1=~0, r2=FDT pointer. */
    mov     r0, #0
    mvn     r1, #0
    mov     r2, r10
    mov     r3, r6
    bl      linux_handoff
    mov     r1, r0
    movw    r0, #:lower16:console_return_message
    movt    r0, #:upper16:console_return_message
    bl      ibec_printf
    b       kernel_out

kernel_bad_checksum:
    mov     r2, r8
    movw    r0, #:lower16:console_bad_checksum_message
    movt    r0, #:upper16:console_bad_checksum_message
    bl      ibec_printf
    b       kernel_out

kernel_invalid:
    movw    r0, #:lower16:console_invalid_message
    movt    r0, #:upper16:console_invalid_message
    bl      ibec_printf

kernel_out:
    mov     r0, #0
    pop     {r4-r10, pc}
.size boot_kernel_image, . - boot_kernel_image

/*
 * Enter the documented 32-bit ARM Linux boot state.  This routine never
 * returns and performs no data-memory access after disabling translation.
 * in: r0/r1/r2 = Linux ABI, r3 = zImage entry.
 */
.type linux_handoff, %function
linux_handoff:
    mov     r8, r0
    mov     r9, r1
    mov     r10, r2
    mov     r11, r3
    cpsid   if

    mrc     p15, 1, r0, c0, c0, 1      /* CLIDR */
    ands    r3, r0, #0x07000000
    mov     r3, r3, lsr #24
    beq     linux_cache_done
    mov     r6, #0
linux_cache_level:
    add     r2, r6, r6, lsl #1
    mov     r1, r0, lsr r2
    and     r1, r1, #7
    cmp     r1, #2
    blt     linux_cache_next
    mov     r12, r6, lsl #1
    mcr     p15, 2, r12, c0, c0, 0     /* CSSELR */
    isb     sy
    mrc     p15, 1, r1, c0, c0, 0      /* CCSIDR */
    and     r2, r1, #7
    add     r2, r2, #4
    ubfx    r4, r1, #3, #10
    clz     r5, r4
    ubfx    r7, r1, #13, #15
linux_cache_way:
    mov     r12, r7
linux_cache_set:
    mov     r1, r6, lsl #1
    orr     r1, r1, r4, lsl r5
    orr     r1, r1, r12, lsl r2
    mcr     p15, 0, r1, c7, c14, 2     /* DCCISW */
    subs    r12, r12, #1
    bge     linux_cache_set
    subs    r4, r4, #1
    bge     linux_cache_way
linux_cache_next:
    add     r6, r6, #1
    cmp     r6, r3
    blo     linux_cache_level
linux_cache_done:
    mov     r0, #0
    mcr     p15, 2, r0, c0, c0, 0
    dsb     sy
    mcr     p15, 0, r0, c7, c5, 0      /* invalidate I-cache */
    mcr     p15, 0, r0, c7, c5, 6      /* invalidate branch predictor */
    dsb     sy
    isb     sy
    mrc     p15, 0, r0, c1, c0, 0
    bic     r0, r0, #1                  /* MMU off */
    bic     r0, r0, #4                  /* D-cache off */
    bic     r0, r0, #0x1000             /* I-cache off */
    mcr     p15, 0, r0, c1, c0, 0
    isb     sy

    /*
     * A5 exposes its PL310 at physical 0x0e000000.  L1 is clean and the
     * MMU is now off, so drain the outer cache to DRAM and disable it before
     * entering a kernel that assumes all data caches are off.
     */
    movw    r4, #0x0000
    movt    r4, #0x0e00
    ldr     r6, [r4, #0x100]
    tst     r6, #1
    beq     linux_l2_done
    movw    r5, #0xffff
    str     r5, [r4, #0x7fc]             /* clean+invalidate by way */
linux_l2_wait:
    ldr     r6, [r4, #0x7fc]
    tst     r6, r5
    bne     linux_l2_wait
    mov     r6, #0
    str     r6, [r4, #0x730]             /* cache sync */
    dsb     sy
    str     r6, [r4, #0x100]             /* PL310 control: disabled */
linux_l2_done:
    dsb     sy
    isb     sy
    mov     r0, r8
    mov     r1, r9
    mov     r2, r10
    bx      r11
.size linux_handoff, . - linux_handoff

/* Draw a thick white frame through the active iBEC display callback. */
.type ibec_display_diag, %function
ibec_display_diag:
    push    {r4-r11, r12, lr}
    movw    r4, #0x8130
    movt    r4, #0x9ff4
    ldrb    r8, [r4]
    movw    r4, #0x8150
    movt    r4, #0x9ff4
    ldr     r4, [r4]
    mov     r5, #0
    cmp     r4, #0
    ldrne   r5, [r4, #0x1c]

    mov     r1, r8
    mov     r2, r4
    mov     r3, r5
    movw    r0, #:lower16:console_display_message
    movt    r0, #:upper16:console_display_message
    bl      ibec_printf

    cmp     r4, #0
    beq     display_diag_done
    ldr     r1, [r4, #0]
    ldr     r2, [r4, #0x10]
    movw    r0, #:lower16:console_fb_message
    movt    r0, #:upper16:console_fb_message
    bl      ibec_printf

    cmp     r8, #1
    bne     display_diag_done
    cmp     r4, #0
    beq     display_diag_done
    cmp     r5, #0
    beq     display_diag_done

    /* Top and bottom: y=180..199 and y=760..779, x=40..599. */
    mov     r6, #180
display_h_row:
    mov     r7, #40
display_h_col:
    mov     r0, r4
    mov     r1, r7
    mov     r2, r6
    mvn     r3, #0
    blx     r5
    add     r7, r7, #1
    cmp     r7, #600
    blo     display_h_col
    add     r6, r6, #1
    cmp     r6, #200
    blo     display_h_row
    movw    r6, #760
display_h2_row:
    mov     r7, #40
display_h2_col:
    mov     r0, r4
    mov     r1, r7
    mov     r2, r6
    mvn     r3, #0
    blx     r5
    add     r7, r7, #1
    cmp     r7, #600
    blo     display_h2_col
    add     r6, r6, #1
    cmp     r6, #780
    blo     display_h2_row

    /* Left and right: x=40..59 and x=580..599, y=200..759. */
    mov     r6, #200
display_v_row:
    mov     r7, #40
display_v_col:
    mov     r0, r4
    mov     r1, r7
    mov     r2, r6
    mvn     r3, #0
    blx     r5
    add     r7, r7, #1
    cmp     r7, #60
    blo     display_v_col
    movw    r7, #580
display_v2_col:
    mov     r0, r4
    mov     r1, r7
    mov     r2, r6
    mvn     r3, #0
    blx     r5
    add     r7, r7, #1
    cmp     r7, #600
    blo     display_v2_col
    add     r6, r6, #1
    cmp     r6, #760
    blo     display_v_row

display_diag_done:
    pop     {r4-r11, r12, pc}
.size ibec_display_diag, . - ibec_display_diag

.balign 4
command_status: .asciz "status"
command_peek:   .asciz "peek"
command_app:    .asciz "app"
command_boot:   .asciz "boot"
command_regs:   .asciz "regs"
command_ios:    .asciz "ios"
.balign 4
console_help_message:
    .asciz  "N94BOOT commands: status | peek <addr> | app | boot | regs | ios\n"
console_status_message:
    .asciz  "N94BOOT status: stage2=%08x svc=%08x app=%08x\n"
console_checksum_message:
    .asciz  "N94BOOT app checksum: actual=%08x expected=%08x\n"
console_peek_message:
    .asciz  "N94BOOT [%08x] = %08x\n"
console_denied_message:
    .asciz  "N94BOOT peek denied or unaligned\n"
console_app_message:
    .asciz  "N94BOOT app returned %u\n"
console_boot_message:
    .asciz  "N94BOOT booting N94K entry=%08x size=%u\n"
console_dtb_message:
    .asciz  "N94BOOT Linux DTB=%08x size=%u\n"
console_return_message:
    .asciz  "N94BOOT N94K returned %08x\n"
console_display_message:
    .asciz  "N94BOOT display ready=%u object=%08x pixel=%08x\n"
console_fb_message:
    .asciz  "N94BOOT framebuffer=%08x stride=%u\n"
console_kernel_header_message:
    .asciz  "N94BOOT N94K header magic=%08x entry=%08x size=%u\n"
console_kernel_sum_message:
    .asciz  "N94BOOT N94K checksum actual=%08x expected=%08x\n"
console_regs_message1:
    .asciz  "N94BOOT SCTLR=%08x TTBR0=%08x TTBR1=%08x\n"
console_regs_message2:
    .asciz  "N94BOOT TTBCR=%08x DACR=%08x VBAR=%08x\n"
mmu_map_message1:
    .asciz  "N94BOOT MMU base=%08x L1[000]=%08x L1[800]=%08x\n"
mmu_map_message2:
    .asciz  "N94BOOT MMU L1[810]=%08x L1[9ff]=%08x\n"
console_bad_checksum_message:
    .asciz  "N94BOOT bad N94K checksum: actual=%08x expected=%08x\n"
console_invalid_message:
    .asciz  "N94BOOT no valid N94K image at 0x84000000\n"
console_ios_message:
    .asciz  "N94BOOT rebooting to iOS\n"
stage2_ok_message:
    .asciz  "N94BOOT: stage2 VBAR/SVC OK\n"
stage3_result_message:
    .asciz  "N94BOOT: stage3 return=%u\n"

/*
 * Resident third-stage loader, invoked through iBEC's `reset` command.
 * Image header at APP_BASE:
 *   +0 magic, +4 version, +8 entry, +12 size, +16 checksum, +20..31 reserved
 * The payload begins at APP_ENTRY and returns APP_RETURN on success.
 */
.balign 4
.global boot_app_handler
.type boot_app_handler, %function
boot_app_handler:
    push    {r4-r11, r12, lr}
    mov     r11, sp
    mrs     r9, cpsr
    cpsid   if
    movw    sp, #:lower16:PRIVATE_STACK_TOP
    movt    sp, #:upper16:PRIVATE_STACK_TOP

    /*
     * Execute the position-independent leaf app directly from the original
     * USB upload.  Stage 1 itself is already executing from this buffer, so
     * this removes the copied-code/cache path from the experiment.
     */
    movw    r4, #:lower16:BUNDLE_HEADER
    movt    r4, #:upper16:BUNDLE_HEADER
    ldr     r0, [r4, #24]         /* app image offset in bundle */
    ldr     r1, [r4, #28]         /* complete app image length */
    cmp     r1, #32
    blo     app_failed
    cmp     r1, #0x2000
    bhi     app_failed
    add     r4, r4, r0            /* embedded app image header */

    ldr     r0, [r4, #0]
    movw    r1, #:lower16:APP_MAGIC
    movt    r1, #:upper16:APP_MAGIC
    cmp     r0, r1
    bne     app_failed
    ldr     r0, [r4, #4]
    cmp     r0, #1
    bne     app_failed

    ldr     r6, [r4, #8]          /* declared copied-image entry */
    ldr     r7, [r4, #12]         /* size */
    ldr     r8, [r4, #16]         /* additive byte checksum */
    movw    r0, #:lower16:APP_ENTRY
    movt    r0, #:upper16:APP_ENTRY
    cmp     r6, r0
    bne     app_failed
    cmp     r7, #0
    beq     app_failed
    cmp     r7, #0x1000
    bhi     app_failed

    add     r10, r4, #64          /* vectors + actual in-bundle entry */
    mov     r0, r10
    mov     r1, #0
    mov     r2, r7
app_sum:
    ldrb    r3, [r0], #1
    add     r1, r1, r3
    subs    r2, r2, #1
    bne     app_sum
    movw    r2, #:lower16:stage_status
    movt    r2, #:upper16:stage_status
    str     r1, [r2, #16]         /* observed additive checksum */
    str     r8, [r2, #20]         /* header checksum */

    /* Mini stage begins with push {r4-r12,lr} (0xe92d5ff0). */
    ldr     r3, [r10]
    movw    r2, #0x5ff0
    movt    r2, #0xe92d
    cmp     r3, r2
    bne     app_failed

    mov     r0, r4                /* pass image header as boot_info */
    blx     r10
    movw    r1, #:lower16:APP_RETURN
    movt    r1, #:upper16:APP_RETURN
    cmp     r0, r1
    bne     app_failed
    movw    r2, #:lower16:APP_MARKER
    movt    r2, #:upper16:APP_MARKER
    ldr     r0, [r2]
    cmp     r0, r1
    bne     app_failed

    mov     r5, #0
    b       app_out

app_failed:
    mov     r5, #1
app_out:
    mov     sp, r11
    msr     cpsr_c, r9
    mov     r0, r5
    pop     {r4-r11, r12, pc}
.size boot_app_handler, . - boot_app_handler

.section .bss, "aw", %nobits
.balign 16
.global stage_status
stage_status:
    .space 64
