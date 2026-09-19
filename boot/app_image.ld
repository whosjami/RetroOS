ENTRY(app_image)
SECTIONS
{
    . = 0x80008000;
    .image : { KEEP(*(.rodata.image)) }
    /DISCARD/ : { *(.ARM.attributes) *(.comment) }
}
