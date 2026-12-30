# OSCAR 2 oximetry auto-import launcher (Windows PowerShell 5.1+)
# Requires OSCAR 2.1.1 or newer for command-line imports.

$ErrorActionPreference = 'Stop'

###############################################################################
# USER CONFIGURATION
###############################################################################

# Standard OSCAR 2 Windows install path. Change this for a portable/custom install.
$OscarExe = Join-Path $env:ProgramFiles 'OSCAR20\OSCAR.exe'

# Folder containing the original oximeter recordings. Subdirectories are scanned.
$OximetryFolder = Join-Path $HOME 'Oximetry'

# Optional exact OSCAR profile name. Leave empty to let OSCAR choose its profile.
# If multiple profiles exist, set this explicitly unless OSCAR is configured to
# automatically load the last-used profile.
$ProfileName = ''

# Contec CMS50 file loader. Use CMS50F37 instead only if that is the loader your
# particular Contec file/device requires. The CLI supports both loader names.
$Cms50Loader = 'CMS50'

###############################################################################
# END USER CONFIGURATION
###############################################################################

$LogDirectory = Join-Path $env:LOCALAPPDATA 'OSCAR-Oximetry-Import'
$LogFile = Join-Path $LogDirectory 'launcher.log'
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null

function Write-Log {
    param([Parameter(Mandatory = $true)][string]$Message)
    $Timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
    Add-Content -LiteralPath $LogFile -Value "[$Timestamp] $Message"
}

function Test-OscarRunning {
    $Processes = @(Get-Process -Name 'OSCAR', 'OSCAR20' -ErrorAction SilentlyContinue)
    return ($Processes.Count -gt 0)
}

Write-Log '========== LAUNCH =========='
Write-Log "Oximetry folder: $OximetryFolder"

if (-not (Test-Path -LiteralPath $OscarExe -PathType Leaf)) {
    Write-Log "ERROR: OSCAR executable not found: $OscarExe"
    Write-Error "OSCAR executable not found. Edit `$OscarExe in this script."
    exit 1
}

if (-not (Test-Path -LiteralPath $OximetryFolder -PathType Container)) {
    Write-Log "ERROR: Oximetry folder does not exist: $OximetryFolder"
    Write-Error "Oximetry folder does not exist. Edit `$OximetryFolder in this script."
    exit 1
}

try {
    $CandidateFiles = @(
        Get-ChildItem -LiteralPath $OximetryFolder -File -Recurse -ErrorAction Stop |
            Where-Object {
                $_.Extension.ToLowerInvariant() -in @('.bin', '.vld', '.spo', '.spor', '.spo2', '.dat', '.csv')
            } |
            Sort-Object -Property FullName
    )
}
catch {
    Write-Log "ERROR while scanning oximetry folder: $($_.Exception.Message)"
    Write-Error "Could not scan the oximetry folder. See $LogFile"
    exit 1
}

$ImportArguments = @()
$ViatomCount = 0
$Cms50Count = 0
$Md300w1Count = 0
$CsvCount = 0

foreach ($File in $CandidateFiles) {
    $Extension = $File.Extension.ToLowerInvariant()

    if ($Extension -in @('.bin', '.vld')) {
        $Loader = 'Viatom'
        $ViatomCount++
    }
    elseif ($Extension -in @('.spo', '.spor', '.spo2')) {
        $Loader = $Cms50Loader
        $Cms50Count++
    }
    elseif ($Extension -eq '.dat') {
        $Loader = 'MD300W1'
        $Md300w1Count++
    }
    elseif ($Extension -eq '.csv') {
        $CsvCount++
        Write-Log "CSV not submitted to command line (no documented CSV CLI loader): $($File.FullName)"
        continue
    }
    else {
        continue
    }

    Write-Log "Queueing [$Loader]: $($File.FullName)"
    $ImportArguments += @('--import', $Loader, $File.FullName)
}

Write-Log "Discovered: Viatom=$ViatomCount, CMS50=$Cms50Count, MD300W1=$Md300w1Count, CSV(manual)=$CsvCount"

if ($ImportArguments.Count -gt 0) {
    $CliArguments = @()
    if (-not [string]::IsNullOrWhiteSpace($ProfileName)) {
        $CliArguments += @('--profile', $ProfileName)
    }
    $CliArguments += $ImportArguments

    Write-Log 'Starting OSCAR batch import.'
    & $OscarExe @CliArguments
    $ImportExitCode = $LASTEXITCODE
    Write-Log "OSCAR import exit code: $ImportExitCode"

    if ($ImportExitCode -ne 0) {
        Write-Log 'ERROR: Import failed or OSCAR could not accept the import.'
        Write-Error "OSCAR oximetry import returned exit code $ImportExitCode. See $LogFile"
        exit $ImportExitCode
    }
}
else {
    Write-Log 'No command-line-importable recordings found.'
}

# --import runs in batch mode. Reuse an already-open OSCAR window; otherwise
# start the normal GUI after the import has finished.
if (Test-OscarRunning) {
    Write-Log 'OSCAR is already running; leaving the existing window open.'
    exit 0
}

Write-Log "Launching OSCAR graphical interface: $OscarExe"
Start-Process -FilePath $OscarExe
exit 0
