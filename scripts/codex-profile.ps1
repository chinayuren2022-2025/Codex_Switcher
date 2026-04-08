[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Command = "menu",

    [Parameter(Position = 1)]
    [string]$Name,

    [Parameter(Position = 2)]
    [int]$Count = 20,

    [switch]$NoRestartHint,
    [switch]$SkipAutoSave
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-CodexRoot {
    return Join-Path $env:USERPROFILE ".codex"
}

function Get-ProfilesRoot {
    return Join-Path (Get-CodexRoot) "profiles"
}

function Get-LiveConfigPath {
    return Join-Path (Get-CodexRoot) "config.toml"
}

function Get-LiveAuthPath {
    return Join-Path (Get-CodexRoot) "auth.json"
}

function Get-StatePath {
    return Join-Path (Get-ProfilesRoot) "state.json"
}

function Get-HistoryPath {
    return Join-Path (Get-ProfilesRoot) "history.jsonl"
}

function Ensure-ProfilesRoot {
    $profilesRoot = Get-ProfilesRoot
    if (-not (Test-Path $profilesRoot)) {
        New-Item -ItemType Directory -Force $profilesRoot | Out-Null
    }

    $historyPath = Get-HistoryPath
    if (-not (Test-Path $historyPath)) {
        New-Item -ItemType File -Force $historyPath | Out-Null
    }
}

function Get-InternalProfileDirectory {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    return Join-Path (Get-ProfilesRoot) $ProfileName
}

function Get-ProfileConfigPath {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    return Join-Path (Get-ProfileDirectory $ProfileName) "config.toml"
}

function Get-ProfileAuthPath {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    return Join-Path (Get-ProfileDirectory $ProfileName) "auth.json"
}

function Get-ProfileMetaPath {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    return Join-Path (Get-InternalProfileDirectory $ProfileName) "profile.json"
}

function Read-JsonFile {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path $Path)) {
        return $null
    }

    $raw = Get-Content -Raw -Path $Path
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return $null
    }

    return $raw | ConvertFrom-Json
}

function Write-JsonFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]$Value
    )

    $directory = Split-Path -Parent $Path
    if (-not (Test-Path $directory)) {
        New-Item -ItemType Directory -Force $directory | Out-Null
    }

    $json = $Value | ConvertTo-Json -Depth 8
    Set-Content -Path $Path -Value $json -Encoding UTF8
}

function Get-ProfileMetadata {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    $meta = Read-JsonFile (Get-ProfileMetaPath $ProfileName)
    if ($null -eq $meta) {
        return [pscustomobject]@{
            name                   = $ProfileName
            description            = ""
            source_dir             = $null
            capture_auth_on_leave  = $false
            clear_auth_on_activate = $false
            env                    = [pscustomobject]@{}
        }
    }

    if ($null -eq $meta.env) {
        $meta | Add-Member -NotePropertyName env -NotePropertyValue ([pscustomobject]@{}) -Force
    }

    if ($null -eq $meta.capture_auth_on_leave) {
        $meta | Add-Member -NotePropertyName capture_auth_on_leave -NotePropertyValue $false -Force
    }

    if ($null -eq $meta.clear_auth_on_activate) {
        $meta | Add-Member -NotePropertyName clear_auth_on_activate -NotePropertyValue $false -Force
    }

    if ($null -eq ($meta.PSObject.Properties["source_dir"])) {
        $meta | Add-Member -NotePropertyName source_dir -NotePropertyValue $null -Force
    }

    return $meta
}

function Get-ProfileDataDirectory {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    $internalDirectory = Get-InternalProfileDirectory $ProfileName
    $metaPath = Get-ProfileMetaPath $ProfileName
    if (-not (Test-Path $metaPath)) {
        return $internalDirectory
    }

    $meta = Read-JsonFile $metaPath
    if ($null -ne $meta -and $null -ne ($meta.PSObject.Properties["source_dir"]) -and $null -ne $meta.source_dir -and -not [string]::IsNullOrWhiteSpace([string]$meta.source_dir)) {
        return [string]$meta.source_dir
    }

    return $internalDirectory
}

function Get-ProfileDirectory {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    return Get-ProfileDataDirectory $ProfileName
}

function Get-State {
    $state = Read-JsonFile (Get-StatePath)
    if ($null -eq $state) {
        return [pscustomobject]@{
            active_profile   = $null
            last_switched_at = $null
        }
    }

    return $state
}

function Set-State {
    param(
        [Parameter(Mandatory = $true)][string]$ProfileName
    )

    Write-JsonFile -Path (Get-StatePath) -Value ([pscustomobject]@{
        active_profile   = $ProfileName
        last_switched_at = (Get-Date).ToUniversalTime().ToString("o")
    })
}

function Get-ProfileDirectories {
    Ensure-ProfilesRoot
    return Get-ChildItem -Path (Get-ProfilesRoot) -Directory | Sort-Object Name
}

function Get-EnvMap {
    param($Meta)

    $result = @{}
    if ($null -eq $Meta -or $null -eq $Meta.env) {
        return $result
    }

    foreach ($property in $Meta.env.PSObject.Properties) {
        $result[$property.Name] = [string]$property.Value
    }

    return $result
}

function Save-LiveStateToProfile {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    $profileDirectory = Get-ProfileDirectory $ProfileName
    if (-not (Test-Path $profileDirectory)) {
        New-Item -ItemType Directory -Force $profileDirectory | Out-Null
    }

    Copy-Item -Force (Get-LiveConfigPath) (Get-ProfileConfigPath $ProfileName)

    $meta = Get-ProfileMetadata $ProfileName
    $profileAuthPath = Get-ProfileAuthPath $ProfileName
    $liveAuthPath = Get-LiveAuthPath

    if ($meta.capture_auth_on_leave -and (Test-Path $liveAuthPath)) {
        Copy-Item -Force $liveAuthPath $profileAuthPath
    }
}

function Sync-ProcessAndUserEnv {
    param(
        [Parameter(Mandatory = $true)][hashtable]$PreviousEnv,
        [Parameter(Mandatory = $true)][hashtable]$NextEnv
    )

    foreach ($key in $PreviousEnv.Keys) {
        if (-not $NextEnv.ContainsKey($key)) {
            [Environment]::SetEnvironmentVariable($key, $null, "User")
            Remove-Item -Path "Env:$key" -ErrorAction SilentlyContinue
        }
    }

    foreach ($key in $NextEnv.Keys) {
        $value = $NextEnv[$key]
        [Environment]::SetEnvironmentVariable($key, $value, "User")
        Set-Item -Path "Env:$key" -Value $value
    }
}

function Add-HistoryEntry {
    param(
        [string]$FromProfile,
        [Parameter(Mandatory = $true)][string]$ToProfile
    )

    $entry = [pscustomobject]@{
        timestamp = (Get-Date).ToUniversalTime().ToString("o")
        from      = $FromProfile
        to        = $ToProfile
        user      = $env:USERNAME
        machine   = $env:COMPUTERNAME
    }

    $line = $entry | ConvertTo-Json -Compress
    Add-Content -Path (Get-HistoryPath) -Value $line -Encoding UTF8
}

function Assert-ProfileExists {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    $profileDirectory = Get-ProfileDirectory $ProfileName
    if (-not (Test-Path $profileDirectory)) {
        throw "Profile '$ProfileName' does not exist."
    }

    $configPath = Get-ProfileConfigPath $ProfileName
    if (-not (Test-Path $configPath)) {
        throw "Profile '$ProfileName' is missing config.toml."
    }
}

function Switch-Profile {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    Ensure-ProfilesRoot
    Assert-ProfileExists $ProfileName

    $state = Get-State
    $previousProfile = $state.active_profile
    $isSameProfile = (-not [string]::IsNullOrWhiteSpace($previousProfile)) -and ($previousProfile -eq $ProfileName)

    if (-not $SkipAutoSave -and -not [string]::IsNullOrWhiteSpace($previousProfile) -and -not $isSameProfile) {
        Save-LiveStateToProfile $previousProfile
    }

    $previousMeta = if ([string]::IsNullOrWhiteSpace($previousProfile)) { $null } else { Get-ProfileMetadata $previousProfile }
    $targetMeta = Get-ProfileMetadata $ProfileName

    Copy-Item -Force (Get-ProfileConfigPath $ProfileName) (Get-LiveConfigPath)

    $profileAuthPath = Get-ProfileAuthPath $ProfileName
    $liveAuthPath = Get-LiveAuthPath
    if (Test-Path $profileAuthPath) {
        Copy-Item -Force $profileAuthPath $liveAuthPath
    } elseif ($targetMeta.clear_auth_on_activate -and (Test-Path $liveAuthPath)) {
        Remove-Item -Force $liveAuthPath
    }

    $previousEnv = Get-EnvMap $previousMeta
    $nextEnv = Get-EnvMap $targetMeta
    Sync-ProcessAndUserEnv -PreviousEnv $previousEnv -NextEnv $nextEnv

    Set-State $ProfileName
    if (-not $isSameProfile) {
        Add-HistoryEntry -FromProfile $previousProfile -ToProfile $ProfileName
    }

    Write-Host ""
    Write-Host ("Active profile: {0}" -f $ProfileName) -ForegroundColor Green
    if ($isSameProfile) {
        Write-Host "Note:          Re-applied the currently active profile."
    }
    if (-not [string]::IsNullOrWhiteSpace($targetMeta.description)) {
        Write-Host ("Description:   {0}" -f $targetMeta.description)
    }
    Write-Host ("Config:        {0}" -f (Get-LiveConfigPath))
    if ($nextEnv.Count -gt 0) {
        Write-Host ("User env:      {0}" -f (($nextEnv.Keys | Sort-Object) -join ", "))
    }
    if (-not $NoRestartHint) {
        Write-Host ""
        Write-Host "Restart Codex Desktop / IDE to ensure the new profile is picked up."
    }
}

function Save-CurrentProfile {
    param([Parameter(Mandatory = $true)][string]$ProfileName)

    Ensure-ProfilesRoot
    $internalDirectory = Get-InternalProfileDirectory $ProfileName
    if (-not (Test-Path $internalDirectory)) {
        New-Item -ItemType Directory -Force $internalDirectory | Out-Null
    }

    $profileDirectory = Get-ProfileDirectory $ProfileName
    if (-not (Test-Path $profileDirectory)) {
        New-Item -ItemType Directory -Force $profileDirectory | Out-Null
    }

    Copy-Item -Force (Get-LiveConfigPath) (Get-ProfileConfigPath $ProfileName)
    if (Test-Path (Get-LiveAuthPath)) {
        Copy-Item -Force (Get-LiveAuthPath) (Get-ProfileAuthPath $ProfileName)
    }

    $existingMeta = Get-ProfileMetadata $ProfileName
    Write-JsonFile -Path (Get-ProfileMetaPath $ProfileName) -Value ([pscustomobject]@{
        name                   = $ProfileName
        description            = $existingMeta.description
        source_dir             = $existingMeta.source_dir
        capture_auth_on_leave  = $existingMeta.capture_auth_on_leave
        clear_auth_on_activate = $existingMeta.clear_auth_on_activate
        env                    = $existingMeta.env
        updated_at             = (Get-Date).ToUniversalTime().ToString("o")
    })

    Write-Host ("Saved current live config/auth into profile '{0}'." -f $ProfileName) -ForegroundColor Green
}

function Show-CurrentProfile {
    $state = Get-State
    if ([string]::IsNullOrWhiteSpace($state.active_profile)) {
        Write-Host "No active profile is recorded yet."
        return
    }

    $meta = Get-ProfileMetadata $state.active_profile
    Write-Host ("Active profile: {0}" -f $state.active_profile) -ForegroundColor Green
    if (-not [string]::IsNullOrWhiteSpace($meta.description)) {
        Write-Host ("Description:   {0}" -f $meta.description)
    }
    if ($state.last_switched_at) {
        Write-Host ("Last switched: {0}" -f $state.last_switched_at)
    }
}

function Show-Profiles {
    $state = Get-State
    $profiles = foreach ($directory in Get-ProfileDirectories) {
        $meta = Get-ProfileMetadata $directory.Name
        $dataDirectory = Get-ProfileDirectory $directory.Name
        [pscustomobject]@{
            Active      = if ($state.active_profile -eq $directory.Name) { "*" } else { "" }
            Name        = $directory.Name
            HasAuth     = Test-Path (Get-ProfileAuthPath $directory.Name)
            Updated     = if (Test-Path $dataDirectory) { (Get-Item $dataDirectory).LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss") } else { "" }
            Description = $meta.description
        }
    }

    if ($profiles.Count -eq 0) {
        Write-Host "No profiles found."
        return
    }

    $profiles | Format-Table -AutoSize
}

function Show-History {
    param([int]$Take = 20)

    Ensure-ProfilesRoot
    $historyPath = Get-HistoryPath
    $lines = Get-Content -Path $historyPath | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    if ($lines.Count -eq 0) {
        Write-Host "No switch history yet."
        return
    }

    $entries = foreach ($line in $lines) {
        $entry = $line | ConvertFrom-Json
        [pscustomobject]@{
            Timestamp = $entry.timestamp
            From      = $entry.from
            To        = $entry.to
            User      = $entry.user
            Machine   = $entry.machine
        }
    }

    $entries | Select-Object -Last $Take | Format-Table -AutoSize
}

function Show-Menu {
    $profiles = Get-ProfileDirectories
    if ($profiles.Count -eq 0) {
        Write-Host "No profiles found."
        return
    }

    $state = Get-State
    Write-Host ""
    Write-Host "Codex profiles" -ForegroundColor Cyan
    for ($index = 0; $index -lt $profiles.Count; $index++) {
        $name = $profiles[$index].Name
        $marker = if ($state.active_profile -eq $name) { "*" } else { " " }
        Write-Host ("[{0}] {1} {2}" -f ($index + 1), $marker, $name)
    }
    Write-Host ""
    $choice = Read-Host "Select profile number (Enter to cancel)"
    if ([string]::IsNullOrWhiteSpace($choice)) {
        Write-Host "Canceled."
        return
    }

    $number = 0
    if (-not [int]::TryParse($choice, [ref]$number)) {
        throw "Invalid selection."
    }

    if ($number -lt 1 -or $number -gt $profiles.Count) {
        throw "Selection out of range."
    }

    Switch-Profile -ProfileName $profiles[$number - 1].Name
}

switch ($Command.ToLowerInvariant()) {
    "menu"    { Show-Menu }
    "list"    { Show-Profiles }
    "current" { Show-CurrentProfile }
    "history" { Show-History -Take $Count }
    "switch"  {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            throw "Usage: codex-profile.ps1 switch <profile-name>"
        }
        Switch-Profile -ProfileName $Name
    }
    "save"    {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            throw "Usage: codex-profile.ps1 save <profile-name>"
        }
        Save-CurrentProfile -ProfileName $Name
    }
    default   {
        throw "Unknown command '$Command'. Supported: menu, list, current, history, switch, save"
    }
}
