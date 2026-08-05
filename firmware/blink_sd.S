.section .text
.globl _start
.equ GPIO, 0xf0000000
.equ MILLIS, 0xf0000020

_start:
    li s0, GPIO
loop:
    li a0, 4                 # Blue: LD0_B
    jal ra, set_color_delay
    li a0, 1                 # Red: LD0_R
    jal ra, set_color_delay
    li a0, 2                 # Green: LD0_G
    jal ra, set_color_delay
    j loop

set_color_delay:
    sw a0, 0(s0)
    lw t0, 32(s0)
    li t1, 1000
    add t0, t0, t1
wait_one_second:
    lw t2, 32(s0)
    bltu t2, t0, wait_one_second
    ret