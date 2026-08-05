$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path $PSScriptRoot -Parent

. 'C:\oss-cad-suite\environment.ps1'
Push-Location $projectRoot
try {
    iverilog -g2012 -s cmod_a7_boot_smoke_tb -o sim\cmod_a7_boot_smoke.vvp `
        sim\cmod_a7_boot_smoke_tb.v src\rv32_soc.v src\rv32i_core.v
    vvp sim\cmod_a7_boot_smoke.vvp
    iverilog -g2012 -s cmod_a7_fat32_boot_tb -o sim\cmod_a7_fat32_boot.vvp `
        sim\cmod_a7_fat32_boot_tb.v src\rv32_soc.v src\rv32i_core.v
    vvp sim\cmod_a7_fat32_boot.vvp
    gtkwave sim\cmod_a7_fat32_boot.vcd
}
finally {
    Pop-Location
}