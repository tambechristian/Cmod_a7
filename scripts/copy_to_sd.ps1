param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z]$')]
    [string]$DriveLetter
)

$source = Join-Path $PSScriptRoot '..\firmware\blink_sd.bin'
$destinationRoot = "$($DriveLetter.ToUpper()):\"

if (-not (Test-Path $source)) {
    throw "Build firmware first: missing $source"
}
if (-not (Test-Path $destinationRoot)) {
    throw "Drive $destinationRoot is not available. Insert the SDHC card in a USB reader first."
}

$volume = Get-Volume -DriveLetter $DriveLetter
if ($volume.DriveType -ne 'Removable') {
    throw "Refusing to copy: $destinationRoot is not reported as removable media."
}
if ($volume.FileSystem -notin @('FAT', 'FAT32', 'exFAT')) {
    throw "Format the card as FAT32 before copying the firmware binary."
}

Copy-Item -Path $source -Destination (Join-Path $destinationRoot 'BLINK.BIN') -Force
Write-Output "Copied BLINK.BIN to $destinationRoot"