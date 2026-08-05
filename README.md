# Cmod A7-35T RV32I and PmodSD example

This Vivado 2026.1 project targets `xc7a35tcpg236-1`. It contains a compact RV32I soft CPU, a 16 KiB boot ROM, 64 KiB executable RAM, a 1 ms timer, GPIO, and an SPI peripheral for PmodSD.

The RGB LED is active low in hardware. Firmware values are logical high: red bit 0, green bit 1, blue bit 2. The included firmware cycles blue, red, green at one-second intervals.

## Build

1. Install a bare-metal RISC-V GCC toolchain and run `make RISCV_PREFIX=riscv-none-elf-` in `firmware`. This produces `blink_sd.bin` and a FAT32 bootloader `firmware.hex`.
2. Run Vivado batch mode from this folder:
   `vivado -mode batch -source scripts/build.tcl`
3. Program the resulting bitstream using Vivado Hardware Manager.

## PmodSD wiring and card use

PmodSD on JA uses JA1/JA2/JA3/JA4 as CS/MOSI/MISO/SCK. The SPI core is mapped at `0xf0000100` (control at +0, byte transfer at +4, received byte readable at +0). It is a raw SPI block for firmware SD/FAT drivers.

An SD-card binary cannot configure the FPGA by itself: build and program the new FPGA bitstream after building the bootloader. At reset the boot ROM initializes an SDHC card in SPI mode, reads FAT32, searches the root directory for the 8.3 filename `BLINK.BIN`, follows its FAT cluster chain, loads it to executable RAM at `0x00004000`, and jumps to it. The card must be FAT32, contain `BLINK.BIN` in its root directory, and the payload must not exceed 28 KiB. Copy it with `powershell -ExecutionPolicy Bypass -File scripts/copy_to_sd.ps1 -DriveLetter E` (replace `E` with the card's drive letter).

The board top-level exposes the user-accessible interfaces listed in the supplied master XDC. The external cellular RAM, QSPI, UART, XADC, and GPIO are currently electrically safe stubs; adding functional controllers for those peripherals is a separate hardware design step.

## Simulation

Run `powershell -ExecutionPolicy Bypass -File scripts/run_boot_smoke.ps1` from the project root. It first checks boot-ROM SPI startup, then emulates an SDHC card containing a minimal FAT32 filesystem with root-directory `BLINK.BIN`. The end-to-end test verifies the payload reaches RAM address `0x00004000` and creates `sim/cmod_a7_fat32_boot.vcd` for GTKWave.