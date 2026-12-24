# KOTOR 1 AMD crash fix.
# Changes 7 bytes in swkotor.exe so the game asks for alpha test GL_ALWAYS instead of GL_GREATER.
# Usage: kotor-amd-crash-fix.ps1 -Action Apply|Undo|Status [-Path <game folder or swkotor.exe>]
param(
    [ValidateSet('Apply', 'Undo', 'Status')][string]$Action = 'Status',
    [string]$Path = ''
)
$ErrorActionPreference = 'Stop'

# Each site is one instruction that loads the alpha function. The byte at Offset is the low
# byte of the constant's address: B0 = 0x73F2B0 (GL_GREATER), BC = 0x73F2BC (GL_ALWAYS).
# Before and After are the surrounding bytes, used to confirm this is the right code.
$Sites = @(
    @{ Offset = 0x501E1; Before = '8B 0D';    After = 'F2 73 00 8B 2D 38 D2 73 00 50 51 FF D5' }
    @{ Offset = 0x5024B; Before = '92 7B 00 A1'; After = 'F2 73 00 52 50 FF D5' }
    @{ Offset = 0x513E0; Before = '7B 00 8B 0D'; After = 'F2 73 00 50 51 FF 15 38 D2 73 00' }
    @{ Offset = 0x7AFDB; Before = '79 00 8B 15'; After = 'F2 73 00 51 52 FF 15 38 D2 73 00' }
    @{ Offset = 0x7AFED; Before = 'C2 04 00 A1'; After = 'F2 73 00 6A 00 50 FF 15 38 D2 73 00' }
    @{ Offset = 0x7B043; Before = '8A 79 00 A1'; After = 'F2 73 00 52 50 FF 15 38 D2 73 00' }
    @{ Offset = 0x7B053; Before = '5E C3 8B 0D'; After = 'F2 73 00 6A 00 51 FF 15 38 D2 73 00' }
)
$Constants = @(
    @{ Offset = 0x33F2B0; Bytes = '04 02 00 00' }   # GL_GREATER
    @{ Offset = 0x33F2BC; Bytes = '07 02 00 00' }   # GL_ALWAYS
)
$Original = 0xB0
$Fixed = 0xBC

function Test-Bytes([byte[]]$Data, [int]$Offset, [string]$Hex) {
    $want = $Hex -split ' '
    if ($Offset -lt 0 -or $Offset + $want.Count -gt $Data.Length) { return $false }
    for ($i = 0; $i -lt $want.Count; $i++) {
        if ($Data[$Offset + $i] -ne [Convert]::ToByte($want[$i], 16)) { return $false }
    }
    return $true
}

# Returns Original, Fixed, Partial or Unknown.
function Get-FixState([byte[]]$Data) {
    foreach ($c in $Constants) {
        if (-not (Test-Bytes $Data $c.Offset $c.Bytes)) { return 'Unknown' }
    }
    $count = 0
    foreach ($s in $Sites) {
        $len = ($s.Before -split ' ').Count
        if (-not (Test-Bytes $Data ($s.Offset - $len) $s.Before)) { return 'Unknown' }
        if (-not (Test-Bytes $Data ($s.Offset + 1) $s.After)) { return 'Unknown' }
        $b = $Data[$s.Offset]
        if ($b -eq $Fixed) { $count++ } elseif ($b -ne $Original) { return 'Unknown' }
    }
    if ($count -eq 0) { return 'Original' }
    if ($count -eq $Sites.Count) { return 'Fixed' }
    return 'Partial'
}

function Find-GameExe([string]$Given) {
    if ($Given) {
        if (Test-Path -LiteralPath $Given -PathType Container) { $Given = Join-Path $Given 'swkotor.exe' }
        if (Test-Path -LiteralPath $Given -PathType Leaf) { return (Resolve-Path -LiteralPath $Given).ProviderPath }
        throw "No swkotor.exe found at: $Given"
    }
    $places = @((Join-Path $PSScriptRoot 'swkotor.exe'), (Join-Path (Split-Path $PSScriptRoot) 'swkotor.exe'))
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if ($steam) {
        $libs = @($steam)
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) {
                $libs += $m.Groups[1].Value -replace '\\\\', '\'
            }
        }
        # Plain string joins: Join-Path fails when a Steam library's drive is unplugged.
        $places += $libs | ForEach-Object { $_.TrimEnd('\', '/') + '\steamapps\common\swkotor\swkotor.exe' }
    }
    foreach ($p in $places) {
        if ([IO.File]::Exists($p)) { return [IO.Path]::GetFullPath($p) }
    }
    throw 'Could not find KOTOR. Put these files in the folder that holds swkotor.exe, then try again.'
}

function Set-FixBytes([string]$Exe, [byte]$Value) {
    $fs = New-Object IO.FileStream($Exe, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        foreach ($s in $Sites) {
            [void]$fs.Seek($s.Offset, [IO.SeekOrigin]::Begin)
            $fs.WriteByte($Value)
        }
    } finally { $fs.Dispose() }
}

try {
    $exe = Find-GameExe $Path
    Write-Host "Game file: $exe"
    $state = Get-FixState ([IO.File]::ReadAllBytes($exe))

    if ($state -eq 'Unknown') {
        throw 'This swkotor.exe is a version this fix does not know (it may be encrypted or a different release). Nothing was changed.'
    }
    if ($Action -eq 'Status') {
        Write-Host "Crash fix state: $state"
        exit 0
    }

    if ($Action -eq 'Apply') { $target = 'Fixed'; $value = $Fixed } else { $target = 'Original'; $value = $Original }
    if ($state -eq $target) {
        if ($Action -eq 'Apply') { Write-Host 'The fix is already in place. Nothing to do.' }
        else { Write-Host 'The fix is not installed. Nothing to do.' }
        exit 0
    }

    if ($Action -eq 'Apply') {
        $backup = "$exe.before-amd-crash-fix.bak"
        if (Test-Path -LiteralPath $backup) {
            $backup = "$exe.before-amd-crash-fix.$(Get-Date -Format yyyyMMdd-HHmmss).bak"
        }
        [IO.File]::Copy($exe, $backup, $false)
        if ((Get-FileHash -LiteralPath $exe).Hash -ne (Get-FileHash -LiteralPath $backup).Hash) {
            throw 'The backup does not match the game file. Nothing was changed.'
        }
        Write-Host "Backup:    $backup"
    }

    Set-FixBytes $exe $value
    if ((Get-FixState ([IO.File]::ReadAllBytes($exe))) -ne $target) {
        throw 'The change did not stick. Copy the .bak file over swkotor.exe to restore it.'
    }
    if ($Action -eq 'Apply') { Write-Host 'Done. The crash fix is installed.' }
    else { Write-Host 'Done. The crash fix is removed.' }
    exit 0
} catch {
    $e = $_.Exception
    while ($e.InnerException) { $e = $e.InnerException }
    Write-Host "STOPPED: $($e.Message)" -ForegroundColor Red
    if ($e -is [UnauthorizedAccessException]) {
        Write-Host 'Windows refused access. Check that swkotor.exe is not read-only, or right-click the .bat and choose Run as administrator.'
    } elseif ($e -is [IO.IOException]) {
        Write-Host 'If KOTOR is running, close it and try again.'
    }
    exit 1
}
