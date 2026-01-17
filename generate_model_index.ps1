param(
    [Parameter(Mandatory=$true)]
    [string]$Root,

    [Parameter(Mandatory=$true)]
    [string]$Out
)

Write-Host "=========================================="
Write-Host "Building model_index.json (joaat -> name)"
Write-Host "Root: $Root"
Write-Host "Out : $Out"
Write-Host "=========================================="

if (!(Test-Path -LiteralPath $Root)) {
    Write-Host "ERROR: Root path not found."
    exit 2
}

# Make sure output directory exists
$outDir = Split-Path -Parent $Out
if (!(Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

# Extensions to scan
$exts = @("ydr","ytyp","ydd")

function Get-JOAAT([string]$s) {
    $s = $s.ToLowerInvariant()
    $h = 0

    foreach ($c in $s.ToCharArray()) {
        $h = ($h + [byte][char]$c) -band 0xFFFFFFFF
        $h = ($h + ($h -shl 10)) -band 0xFFFFFFFF
        $h = ($h -bxor ($h -shr 6)) -band 0xFFFFFFFF
    }

    $h = ($h + ($h -shl 3))  -band 0xFFFFFFFF
    $h = ($h -bxor ($h -shr 11)) -band 0xFFFFFFFF
    $h = ($h + ($h -shl 15)) -band 0xFFFFFFFF

    # IMPORTANT: force 32-bit wrap, NO uint32 cast
    return ($h -band 0xFFFFFFFF)
}

# Force the HashSet type (prevents weird casting)
$namesSet = New-Object -TypeName "System.Collections.Generic.HashSet[string]"
$totalFiles = 0

Write-Host "Scanning files..."

foreach ($ext in $exts) {
    $pattern = "*.$ext"
    $countThisExt = 0

    try {
        foreach ($file in [System.IO.Directory]::EnumerateFiles($Root, $pattern, [System.IO.SearchOption]::AllDirectories)) {
            $totalFiles++
            $countThisExt++

            $base = [System.IO.Path]::GetFileNameWithoutExtension($file).ToLowerInvariant()
            if ($base) { [void]$namesSet.Add($base) }

            if (($totalFiles % 20000) -eq 0) {
                Write-Host ("Scanned files: {0:n0} | Unique names: {1:n0}" -f $totalFiles, $namesSet.Count)
            }
        }
    } catch {
        Write-Host ("WARNING: Error scanning *.{0}: {1}" -f $ext, $_.Exception.Message)
    }

    Write-Host ("Found *.{0} files: {1:n0}" -f $ext, $countThisExt)
}

Write-Host ("Total files scanned: {0:n0}" -f $totalFiles)
Write-Host ("Unique model names : {0:n0}" -f $namesSet.Count)

if ($namesSet.Count -eq 0) {
    Write-Host "ERROR: No model names collected."
    exit 3
}

Write-Host "Hashing + writing JSON..."

$dict = New-Object -TypeName "System.Collections.Generic.Dictionary[string,string]"
$i = 0

# IMPORTANT: iterate the HashSet directly (no ToArray needed)
foreach ($n in $namesSet) {
    $i++
    if (($i % 2000) -eq 0) {
        Write-Host ("Hashed {0:n0}/{1:n0}" -f $i, $namesSet.Count)
    }

    $hash = Get-JOAAT $n
    $dict["$hash"] = $n
}

# Build JSON safely
$ordered = [ordered]@{}
foreach ($k in $dict.Keys) { $ordered[$k] = $dict[$k] }
$json = $ordered | ConvertTo-Json -Depth 2

# IMPORTANT: use LiteralPath because [standalone] contains wildcard characters
Set-Content -LiteralPath $Out -Value $json -Encoding UTF8

Write-Host "=========================================="
Write-Host "DONE"
Write-Host ("Wrote: {0}" -f $Out)
Write-Host ("Entries: {0:n0}" -f $dict.Count)
Write-Host "=========================================="
exit 0
