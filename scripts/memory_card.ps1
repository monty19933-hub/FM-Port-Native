param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("import", "export")]
    [string]$Operation,
    [Parameter(Mandatory = $true)]
    [string]$Source,
    [Parameter(Mandatory = $true)]
    [string]$Destination
)

$ErrorActionPreference = "Stop"
$sourceItem = Get-Item -LiteralPath $Source
if ($sourceItem.Length -ne 131072) {
    throw "Expected a raw 128 KiB PS1 memory card; got $($sourceItem.Length) bytes"
}

$destinationDirectory = Split-Path -Parent $Destination
if ([string]::IsNullOrWhiteSpace($destinationDirectory)) {
    $destinationDirectory = (Get-Location).Path
}
New-Item -ItemType Directory -Force -Path $destinationDirectory | Out-Null
$temporary = Join-Path $destinationDirectory (".fm-memory-card." + [guid]::NewGuid().ToString("N"))

try {
    Copy-Item -LiteralPath $sourceItem.FullName -Destination $temporary
    $sourceHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sourceItem.FullName).Hash.ToLowerInvariant()
    $temporaryHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $temporary).Hash.ToLowerInvariant()
    if ($sourceHash -ne $temporaryHash) {
        throw "Memory-card copy verification failed"
    }
    Move-Item -Force -LiteralPath $temporary -Destination $Destination
    Write-Output "$Operation complete: $Destination"
    Write-Output "sha256: $sourceHash"
} finally {
    if (Test-Path -LiteralPath $temporary) {
        Remove-Item -Force -LiteralPath $temporary
    }
}
