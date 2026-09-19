ENTRY(kernel_image)
SECTIONS
{
    . = 0x81000000;
    .image : { KEEP(*(.rodata.image)) }
    /DISCARD/ : { *(.ARM.attributes) *(.comment) }
}
