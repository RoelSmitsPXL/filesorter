<#
.SYNOPSIS
    Sorteert bestanden in submappen op basis van regels in een JSON-bestand.

.EXAMPLE
    .\Sort-Files.ps1 -SourcePath C:\Test -DryRun
#>

param(
    [string]$SourcePath = (Join-Path $env:USERPROFILE 'Downloads'),
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'sorteer-config.json'),
    [string]$LogPath    = (Join-Path $PSScriptRoot 'sorteer.log'),
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'


# ---------------------------------------------------------------
# Logging: toont een bericht op het scherm en schrijft het weg
# ---------------------------------------------------------------
function Write-Log {
    param(
        [string]$Message,
        [string]$Level = 'INFO'
    )

    $time = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = "[$time] [$Level] $Message"

    # Elk niveau krijgt een eigen kleur
    $color = switch ($Level) {
        'OK'     { 'Green' }
        'WARN'   { 'Yellow' }
        'ERROR'  { 'Red' }
        'DRYRUN' { 'Cyan' }
        default  { 'Gray' }
    }

    Write-Host $line -ForegroundColor $color
    Add-Content -Path $LogPath -Value $line
}


# ---------------------------------------------------------------
# Configuratie: leest het JSON-bestand in
# ---------------------------------------------------------------
function Read-Config {
    param([string]$Path)

    if (-not (Test-Path $Path)) {
        throw "Configuratiebestand niet gevonden: $Path"
    }

    $json = Get-Content $Path -Raw | ConvertFrom-Json

    # Lookup-tabel maken: extensie -> mapnaam
    $map = @{}
    foreach ($rule in $json.rules) {
        foreach ($ext in $rule.extensions) {
            $map[$ext.ToLower()] = $rule.folder
        }
    }

    return [pscustomobject]@{
        Map           = $map
        DefaultFolder = $json.defaultFolder
        Ignore        = @($json.ignore)
    }
}


# ---------------------------------------------------------------
# Bepaalt in welke map een bestand hoort
# ---------------------------------------------------------------
function Get-TargetFolder {
    param(
        [System.IO.FileInfo]$File,
        $Config
    )

    $ext = $File.Extension.ToLower()

    if ($Config.Map.ContainsKey($ext)) {
        return $Config.Map[$ext]
    }

    return $Config.DefaultFolder
}


# ---------------------------------------------------------------
# Controleert of een bestand op de negeerlijst staat
# ---------------------------------------------------------------
function Test-Ignored {
    param(
        [string]$FileName,
        $Config
    )

    foreach ($pattern in $Config.Ignore) {
        if ($FileName -like $pattern) {
            return $true
        }
    }

    return $false
}


# ---------------------------------------------------------------
# Voorkomt overschrijven: foto.jpg wordt foto (1).jpg
# ---------------------------------------------------------------
function Get-UniquePath {
    param(
        [string]$Folder,
        [string]$FileName
    )

    $path    = Join-Path $Folder $FileName
    $base    = [System.IO.Path]::GetFileNameWithoutExtension($FileName)
    $ext     = [System.IO.Path]::GetExtension($FileName)
    $counter = 1

    while (Test-Path $path) {
        $path = Join-Path $Folder "$base ($counter)$ext"
        $counter++
    }

    return $path
}


# ---------------------------------------------------------------
# Hoofdlogica: loopt door alle bestanden en verplaatst ze
# ---------------------------------------------------------------
function Invoke-Sorting {
    param(
        [string]$Root,
        $Config
    )

    $stats = @{ Moved = 0; Skipped = 0; Errors = 0; ByFolder = @{} }
    $files = Get-ChildItem -Path $Root -File

    Write-Log "$($files.Count) bestand(en) gevonden in $Root"

    foreach ($file in $files) {

        # Bestanden op de negeerlijst overslaan
        if (Test-Ignored -FileName $file.Name -Config $Config) {
            Write-Log "Overgeslagen: $($file.Name)" 'WARN'
            $stats.Skipped++
            continue
        }

        $folderName   = Get-TargetFolder -File $file -Config $Config
        $targetFolder = Join-Path $Root $folderName

        # Alleen simuleren?
        if ($DryRun) {
            Write-Log "$($file.Name) -> $folderName" 'DRYRUN'
        }
        else {
            try {
                if (-not (Test-Path $targetFolder)) {
                    New-Item -Path $targetFolder -ItemType Directory | Out-Null
                }

                $destination = Get-UniquePath -Folder $targetFolder -FileName $file.Name
                Move-Item -Path $file.FullName -Destination $destination
                Write-Log "$($file.Name) -> $folderName" 'OK'
            }
            catch {
                Write-Log "Fout bij $($file.Name): $($_.Exception.Message)" 'ERROR'
                $stats.Errors++
                continue
            }
        }

        # Statistieken bijhouden
        $stats.Moved++
        if (-not $stats.ByFolder.ContainsKey($folderName)) {
            $stats.ByFolder[$folderName] = 0
        }
        $stats.ByFolder[$folderName]++
    }

    return $stats
}


# ---------------------------------------------------------------
# Toont een overzicht op het einde
# ---------------------------------------------------------------
function Show-Summary {
    param($Stats)

    Write-Host ''
    Write-Host '========== SAMENVATTING ==========' -ForegroundColor Magenta
    Write-Host "Verplaatst   : $($Stats.Moved)"   -ForegroundColor Green
    Write-Host "Overgeslagen : $($Stats.Skipped)" -ForegroundColor Yellow
    Write-Host "Fouten       : $($Stats.Errors)"  -ForegroundColor Red
    Write-Host ''

    # Staafdiagram per map
    foreach ($item in $Stats.ByFolder.GetEnumerator() | Sort-Object Value -Descending) {
        Write-Host ("{0,-14} {1}" -f $item.Key, ('#' * $item.Value)) -ForegroundColor Cyan
    }

    Write-Host '==================================' -ForegroundColor Magenta
}


# ---------------------------------------------------------------
# Hoofdprogramma
# ---------------------------------------------------------------
try {
    Write-Log '--- Script gestart ---'

    if (-not (Test-Path $SourcePath)) {
        throw "Map niet gevonden: $SourcePath"
    }

    if ($DryRun) {
        Write-Log 'DRY RUN: er wordt niets verplaatst.' 'WARN'
    }

    $config = Read-Config -Path $ConfigPath
    $stats  = Invoke-Sorting -Root $SourcePath -Config $config

    Show-Summary -Stats $stats
    Write-Log '--- Script voltooid ---'
}
catch {
    Write-Log "Kritieke fout: $($_.Exception.Message)" 'ERROR'
    exit 1
}
