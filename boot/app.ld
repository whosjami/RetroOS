ENTRY(_start)
SECTIONS
{
    . = 0x80003020;
    .text : { KEEP(*(.text.start)) *(.text*) *(.rodata*) }
    /DISCARD/ : { *(.ARM.attributes) *(.comment) }
}
