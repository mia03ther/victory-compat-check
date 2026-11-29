[CmdletBinding()]
param(
    [string]$LogPath,
    [ValidateSet('Unconfirmed', 'PlayerPicker', 'Loading', 'Playable')]
    [string]$ObservedStage = 'Unconfirmed',
    [ValidateRange(1, 3600)]
    [int]$LastFrameSamples = 60
)

$ErrorActionPreference = 'Stop'

if (-not $LogPath) {
    $logDir = Join-Path $env:LOCALAPPDATA 'victory\logs'
    if (Test-Path -LiteralPath $logDir -PathType Container) {
        $latest = Get-ChildItem -LiteralPath $logDir -Filter 'victory-nvidia-play-*.log' -File |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
    }
    if (-not $latest) { throw 'No VIctory-NVIDIA play log found. Supply -LogPath.' }
    $LogPath = $latest.FullName
}

$console = 'unknown'
$frameGenRequested = 'unknown'
$streamlineFrameGen = 'unknown'
$upscaler = 'unknown'
$frameCap = $null
$minCommitMiB = $null
$memoryErrors = 0
$deviceErrors = 0
$pressureWarnings = 0
$textureBudgetWarnings = 0
$pipelineWorkers = $null
$seriesSRenderHeight = $null
$frameSamples = [Collections.Generic.Queue[object]]::new()
$framePattern = 'victory_gpu::frame_times: frame times: (\d+) frames, median [\d.]+ ms, p95 [\d.]+, p99 [\d.]+, longest (\d+(?:\.\d+)?); (\d+) over 50 ms, (\d+) over 100 ms'

# Only emit allowlisted values. A raw log can include paths, account names, and identifiers.
$sharing = [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete
$stream = [IO.File]::Open((Get-Item -LiteralPath $LogPath).FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, $sharing)
$reader = [IO.StreamReader]::new($stream)
try {
    while ($null -ne ($line = $reader.ReadLine())) {
        if ($line -match '^# console=(series-[xs])\b') { $console = $Matches[1].ToLowerInvariant() }
        if ($line -match '^# .*\bVICTORY_MENU_FRAMEGEN=(0|[2-6])(?:\s|$)') {
            $frameGenRequested = if ($Matches[1] -eq '0') { 'off' } else { $Matches[1] + 'x' }
        }
        if ($line -match '^# .*\bVICTORY_MENU_FPS=(\d{1,5})(?:\s|$)') { $frameCap = [int]$Matches[1] }
        if ($line -match '^# .*\bVICTORY_MENU_S_RES=(\d{3,4})(?:\s|$)') { $seriesSRenderHeight = [int]$Matches[1] }
        if ($line -match 'Streamline loaded.*\bdlss=(true|false)\b') { $upscaler = $Matches[1].ToLowerInvariant() }
        if ($line -match 'Streamline loaded.*\bframegen=(true|false)\b') { $streamlineFrameGen = $Matches[1].ToLowerInvariant() }
        if ($line -match '\bavailable_commit_mib=(\d{1,8})\b') {
            $commit = [int]$Matches[1]
            if ($null -eq $minCommitMiB -or $commit -lt $minCommitMiB) { $minCommitMiB = $commit }
        }
        if ($line -match '\b(E_OUTOFMEMORY|0x8007000e)\b') { $memoryErrors++ }
        if ($line -match '\b(DXGI_ERROR_DEVICE_(REMOVED|HUNG|RESET)|0x887a000[567])\b') { $deviceErrors++ }
        if ($line -match 'victory_gpu::residency: host memory pressure:') { $pressureWarnings++ }
        if ($line -match 'victory_gpu::draw: textures picked by index: the card has no room') { $textureBudgetWarnings++ }
        if ($line -match 'victory_gpu::pipeline::make: pipeline workers workers=(\d+)\b') { $pipelineWorkers = [int]$Matches[1] }
        if ($line -match $framePattern) {
            if ($frameSamples.Count -eq $LastFrameSamples) { [void]$frameSamples.Dequeue() }
            $frameSamples.Enqueue([pscustomobject]@{
                frames = [int]$Matches[1]
                longestMs = [double]::Parse($Matches[2], [Globalization.CultureInfo]::InvariantCulture)
                over50Ms = [int]$Matches[3]
                over100Ms = [int]$Matches[4]
            })
        }
    }
} finally {
    $reader.Dispose()
}

$ramGiB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
$frameSummary = $null
if ($frameSamples.Count -gt 0) {
    $frames = ($frameSamples | Measure-Object -Property frames -Sum).Sum
    $over100 = ($frameSamples | Measure-Object -Property over100Ms -Sum).Sum
    $frameSummary = [ordered]@{
        sampleCount = $frameSamples.Count
        frames = $frames
        longestMs = ($frameSamples | Measure-Object -Property longestMs -Maximum).Maximum
        over50Ms = ($frameSamples | Measure-Object -Property over50Ms -Sum).Sum
        over100Ms = $over100
        over100MsPercent = if ($frames -gt 0) { [math]::Round(100 * $over100 / $frames, 1) } else { $null }
    }
}
[pscustomobject][ordered]@{
    observedStage = $ObservedStage
    console = $console
    seriesSRenderHeight = if ($console -eq 'series-s') { $seriesSRenderHeight } else { $null }
    pipelineWorkers = $pipelineWorkers
    frameCap = $frameCap
    frameGenerationRequested = $frameGenRequested
    streamlineFrameGenerationOnLoad = $streamlineFrameGen
    streamlineDlssOnLoad = $upscaler
    physicalRamGiB = $ramGiB
    belowReferenceRam = ($ramGiB -lt 31.5)
    lowestLoggedCommitMiB = $minCommitMiB
    outOfMemoryLines = $memoryErrors
    deviceErrorLines = $deviceErrors
    hostMemoryPressureLines = $pressureWarnings
    textureBudgetWarningLines = $textureBudgetWarnings
    recentFrameTimes = $frameSummary
} | ConvertTo-Json
