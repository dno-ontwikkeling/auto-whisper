<#
.SYNOPSIS
    Signs one file with Azure Artifact Signing. Used by Inno Setup as its SignTool, so the setup program and the
    uninstaller it writes are signed too (the signing GitHub Action only sees files that exist before or after).

.DESCRIPTION
    Called by the release workflow (ISCC /S...) with the file Inno wants signed. Needs the `sign` .NET tool on PATH,
    an Azure login (azure/login) and the environment variables AZURE_SIGNING_ENDPOINT, AZURE_SIGNING_ACCOUNT and
    AZURE_SIGNING_PROFILE. See docs/RELEASING.md.
#>
param(
    [Parameter(Mandatory)] [string] $Path
)

$ErrorActionPreference = 'Stop'
$file = Get-Item -LiteralPath $Path

# Inno hands over temporary names such as uninst.e32.tmp, which `sign` would not recognise as a program.
# Sign a copy named .exe and put the signed bytes back.
$work = $file
$copy = $null
if ($file.Extension -notin '.exe', '.dll') {
    $copy = Join-Path ([System.IO.Path]::GetTempPath()) ("sign-" + [guid]::NewGuid().ToString('N') + '.exe')
    Copy-Item -LiteralPath $file.FullName -Destination $copy
    $work = Get-Item -LiteralPath $copy
}

try {
    # `sign` only matches files below its base directory.
    & sign code artifact-signing `
        -ase $env:AZURE_SIGNING_ENDPOINT `
        -asa $env:AZURE_SIGNING_ACCOUNT `
        -ascp $env:AZURE_SIGNING_PROFILE `
        -fd SHA256 `
        -t http://timestamp.acs.microsoft.com `
        -td SHA256 `
        -b $work.DirectoryName `
        $work.Name
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    if ($copy) { Copy-Item -LiteralPath $copy -Destination $file.FullName -Force }
}
finally {
    if ($copy) { Remove-Item -LiteralPath $copy -Force -ErrorAction SilentlyContinue }
}

exit 0
