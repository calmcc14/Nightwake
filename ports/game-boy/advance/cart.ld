ENTRY(_start)
MEMORY {
 rom (rx) : ORIGIN = 0x08000000, LENGTH = 32M
 ram (rwx) : ORIGIN = 0x02000000, LENGTH = 256K
}
SECTIONS {
 .text : { KEEP(*(.entry)) *(.text*) *(.rodata*) . = ALIGN(4); } > rom
 .data : { __data_start = .; *(.data*) . = ALIGN(4); __data_end = .; } > ram AT> rom
 __data_load = LOADADDR(.data);
 .bss (NOLOAD) : { __bss_start = .; *(.bss*) *(COMMON) . = ALIGN(4); __bss_end = .; } > ram
 /DISCARD/ : { *(.comment) *(.ARM.exidx*) *(.ARM.extab*) }
}
