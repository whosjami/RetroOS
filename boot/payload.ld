ENTRY(_start)

MEMORY
{
    LOAD (rwx) : ORIGIN = 0x80000000, LENGTH = 64K
}

SECTIONS
{
    .text :
    {
        KEEP(*(.text.start))
        *(.text*)
        *(.rodata*)
        . = ALIGN(4);
    } > LOAD

    /DISCARD/ :
    {
        *(.ARM.attributes)
        *(.comment)
    }
}

