.syntax unified
.arm
.section .text.start, "ax", %progbits
.global _start
.type _start, %function

.macro DRAW_PIXEL sx, sy
    mov     r0, r4
    mov     r1, #20
    add     r1, r1, r8, lsl #2
    add     r1, r1, #\sy
    mov     r2, #20
    add     r2, r2, r7, lsl #4
    add     r2, r2, r7, lsl #3
    add     r2, r2, r7, lsl #2
    add     r2, r2, r9, lsl #2
    add     r2, r2, #\sx
    mvn     r3, #0
    blx     r5
.endm

/* Pure-assembly 5x7 renderer using the proven iBEC pixel callback. */
_start:
    push    {r4-r11, r12, lr}

    movw    r4, #0x8130
    movt    r4, #0x9ff4
    ldrb    r0, [r4]
    cmp     r0, #1
    bne     done

    movw    r4, #0x8150
    movt    r4, #0x9ff4
    ldr     r4, [r4]
    cmp     r4, #0
    beq     done
    ldr     r5, [r4, #0x1c]

    adr     r6, glyphs
    mov     r7, #0
char_loop:
    mov     r8, #0
row_loop:
    ldrb    r10, [r6, r8]
    mov     r9, #0
col_loop:
    mov     r0, #16
    lsr     r0, r0, r9
    tst     r10, r0
    beq     next_col

    DRAW_PIXEL 0, 0
    DRAW_PIXEL 1, 0
    DRAW_PIXEL 2, 0
    DRAW_PIXEL 3, 0
    DRAW_PIXEL 0, 1
    DRAW_PIXEL 1, 1
    DRAW_PIXEL 2, 1
    DRAW_PIXEL 3, 1
    DRAW_PIXEL 0, 2
    DRAW_PIXEL 1, 2
    DRAW_PIXEL 2, 2
    DRAW_PIXEL 3, 2
    DRAW_PIXEL 0, 3
    DRAW_PIXEL 1, 3
    DRAW_PIXEL 2, 3
    DRAW_PIXEL 3, 3

next_col:
    add     r9, r9, #1
    cmp     r9, #5
    blo     col_loop
    add     r8, r8, #1
    cmp     r8, #7
    blo     row_loop
    add     r6, r6, #7
    add     r7, r7, #1
    cmp     r7, #2
    blo     char_loop

done:
    mov     r0, #0
    pop     {r4-r11, r12, pc}

.balign 4
glyphs:
    .byte 14,17,17,17,17,17,14
    .byte 17,18,20,24,20,18,17

.size _start, . - _start
