ENTRY(_start)
SECTIONS
{
    . = 0x80002000;
    .text : {
        KEEP(*(.text.start))
        . = ALIGN(32);
        KEEP(*(.vectors))
        *(.text*) *(.rodata*)
    }
    . = ALIGN(16);
    __bss_start = .;
    .bss (NOLOAD) : { *(.bss*) *(COMMON) }
    __bss_end = .;
    ASSERT(__bss_end < 0x80003000, "stage2 image/BSS exceeds reserved region")
    /DISCARD/ : { *(.ARM.attributes) *(.comment) }
}
