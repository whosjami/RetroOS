ENTRY(_start)
SECTIONS
{
    . = 0x81000020;
    .text : { KEEP(*(.text.start)) *(.text*) *(.rodata*) }
    /DISCARD/ : { *(.ARM.attributes) *(.comment) }
}
