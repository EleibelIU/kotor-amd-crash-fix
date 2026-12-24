# Tests the patcher against a made-up exe, so no game files are needed.
$ErrorActionPreference = 'Stop'
$script = Join-Path (Split-Path $PSScriptRoot) 'kotor-amd-crash-fix.ps1'
$work = Join-Path ([IO.Path]::GetTempPath()) "kotor fix test $([guid]::NewGuid())"
$exe = Join-Path $work 'swkotor.exe'
$offsets = 0x501E1, 0x5024B, 0x513E0, 0x7AFDB, 0x7AFED, 0x7B043, 0x7B053
$script:failed = 0

function Assert-That([bool]$Condition, [string]$Name) {
    if ($Condition) { Write-Host "PASS  $Name" } else { Write-Host "FAIL  $Name"; $script:failed++ }
}

function Invoke-Patcher([string]$Action) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $script -Action $Action -Path $exe | Out-Null
    return $LASTEXITCODE
}

# Read the signature tables out of the patcher without running it.
$ast = [Management.Automation.Language.Parser]::ParseFile($script, [ref]$null, [ref]$null)
foreach ($name in 'Sites', 'Constants') {
    $node = $ast.Find({ param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and
            $n.Left.Extent.Text -eq "`$$name" }, $true)
    Set-Variable $name (& ([scriptblock]::Create($node.Right.Extent.Text)))
}

function ConvertFrom-Hex([string]$Hex) { return [byte[]]($Hex -split ' ' | ForEach-Object { [Convert]::ToByte($_, 16) }) }

function New-FakeExe {
    $data = New-Object byte[] 0x340000
    foreach ($c in $Constants) { (ConvertFrom-Hex $c.Bytes).CopyTo($data, $c.Offset) }
    foreach ($s in $Sites) {
        $before = ConvertFrom-Hex $s.Before
        $before.CopyTo($data, $s.Offset - $before.Length)
        $data[$s.Offset] = 0xB0
        (ConvertFrom-Hex $s.After).CopyTo($data, $s.Offset + 1)
    }
    return , $data
}

function Get-Hash { return (Get-FileHash -LiteralPath $exe).Hash }

try {
    [void](New-Item -ItemType Directory $work)
    $original = New-FakeExe
    [IO.File]::WriteAllBytes($exe, $original)
    $originalHash = Get-Hash

    Assert-That ((Invoke-Patcher Status) -eq 0) 'status recognizes the exe'
    Assert-That ((Get-Hash) -eq $originalHash) 'status changes nothing'

    Assert-That ((Invoke-Patcher Apply) -eq 0) 'apply succeeds'
    $patched = [IO.File]::ReadAllBytes($exe)
    $changed = @(for ($i = 0; $i -lt $original.Length; $i++) { if ($original[$i] -ne $patched[$i]) { $i } })
    Assert-That (($changed -join ',') -eq ($offsets -join ',')) 'apply changes the 7 documented offsets and nothing else'
    Assert-That (@($offsets | Where-Object { $patched[$_] -ne 0xBC }).Count -eq 0) 'each changed byte is BC'
    $backup = "$exe.before-amd-crash-fix.bak"
    Assert-That ((Get-FileHash -LiteralPath $backup).Hash -eq $originalHash) 'backup matches the original'

    $patchedHash = Get-Hash
    Assert-That ((Invoke-Patcher Apply) -eq 0 -and (Get-Hash) -eq $patchedHash) 'applying twice is harmless'
    Assert-That ((Invoke-Patcher Undo) -eq 0 -and (Get-Hash) -eq $originalHash) 'undo restores the original'

    $other = New-FakeExe
    $other[0x501E3] = 0x90
    [IO.File]::WriteAllBytes($exe, $other)
    $otherHash = Get-Hash
    Assert-That ((Invoke-Patcher Apply) -eq 1 -and (Get-Hash) -eq $otherHash) 'an unknown exe is refused and left alone'
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { Write-Host "$($script:failed) test(s) failed"; exit 1 }
Write-Host 'All tests passed'
exit 0
