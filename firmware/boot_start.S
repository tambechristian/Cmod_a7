.section .text.init
.globl _start
_start:
    lui sp, 0x14
    addi sp, sp, -256
    jal ra, boot_main
halt:
    j halt