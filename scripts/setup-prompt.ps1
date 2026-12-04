# Configure the PowerShell prompt: oh-my-posh with the "pure" theme and the Meslo Nerd Font.
# Windows only. Safe to re-run. Does not sign in to anything.
$ErrorActionPreference = "Continue"

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Error "winget is not installed. Install App Installer from the Microsoft Store and re-run."
    exit 1
}

$id = "JanDeDobbeleer.OhMyPosh"
winget list --id $id --exact --disable-interactivity | Out-Null
$verb = if ($LASTEXITCODE -eq 0) { "upgrade" } else { "install" }
winget $verb --id $id --exact --disable-interactivity --accept-package-agreements --accept-source-agreements
# No applicable upgrade from winget is exit code -1978335189.
if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
    Write-Warning "FAILED $verb $id ($LASTEXITCODE)"
    exit 1
}

# Pick up the new install in this session.
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [Environment]::GetEnvironmentVariable("Path", "User")
if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
    Write-Warning "oh-my-posh is not on PATH yet. Open a new terminal and re-run this script."
    exit 1
}

oh-my-posh font install Meslo
if ($LASTEXITCODE -ne 0) {
    Write-Warning "Meslo Nerd Font install failed ($LASTEXITCODE)."
    exit 1
}

# PowerShell 7 profile. Documents may be redirected to OneDrive, so ask Windows.
$profilePath = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "PowerShell\Microsoft.PowerShell_profile.ps1"
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $profilePath) | Out-Null
$marker = "# copilot-kit prompt"
$existing = if (Test-Path $profilePath) { Get-Content $profilePath -Raw } else { "" }
$oldLines = @(
    $marker
    'if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {'
    '    $theme = Join-Path $env:POSH_THEMES_PATH "pure.omp.json"'
    '    if (-not (Test-Path $theme)) { $theme = "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/pure.omp.json" }'
    '    oh-my-posh init pwsh --config $theme | Invoke-Expression'
    '}'
)
$newLines = @(
    $marker
    'if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {'
    '    $theme = "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/pure.omp.json"'
    '    if ($env:POSH_THEMES_PATH) {'
    '        $localTheme = Join-Path $env:POSH_THEMES_PATH "pure.omp.json"'
    '        if (Test-Path -LiteralPath $localTheme) { $theme = $localTheme }'
    '    }'
    '    oh-my-posh init pwsh --config $theme | Invoke-Expression'
    '}'
)
if ($existing -notmatch [regex]::Escape($marker)) {
    $block = "`r`n" + ($newLines -join "`r`n") + "`r`n"
    Add-Content -Path $profilePath -Value $block -Encoding utf8
    Write-Output "Added oh-my-posh pure theme to $profilePath"
} else {
    $oldPattern = ($oldLines | ForEach-Object { [regex]::Escape($_) }) -join '\r?\n'
    if ($existing -match $oldPattern) {
        $updated = ([regex]::new($oldPattern)).Replace($existing, [System.Text.RegularExpressions.MatchEvaluator]{ $newLines -join "`r`n" }, 1)
        Set-Content -Path $profilePath -Value $updated -Encoding utf8 -NoNewline
        Write-Output "Repaired oh-my-posh pure theme in $profilePath"
    } else {
        Write-Output "Prompt already configured in $profilePath"
    }
}

# Windows Terminal default font. Edits the first settings.json found; skips if a default font is already set.
$font = "MesloLGM Nerd Font"
$candidates = @(
    (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"),
    (Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"),
    (Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json")
)
$wt = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($wt) {
    $text = Get-Content $wt -Raw
    if ($text -match [regex]::Escape($font)) {
        Write-Output "Windows Terminal already uses $font"
    } elseif ($text -match '"defaults"\s*:\s*\{') {
        if ($text -match '"defaults"\s*:\s*\{[^{}]*"font"') {
            Write-Warning "Windows Terminal defaults already set a font. Set it to '$font' yourself."
        } else {
            $text = [regex]::Replace($text, '("defaults"\s*:\s*\{)(\s*\})?', {
                param($m)
                if ($m.Groups[2].Success) { "$($m.Groups[1].Value)`r`n            `"font`": { `"face`": `"$font`" }`r`n        }" }
                else { "$($m.Groups[1].Value)`r`n            `"font`": { `"face`": `"$font`" }," }
            }, 1)
            Copy-Item $wt "$wt.bak" -Force
            Set-Content -Path $wt -Value $text -Encoding utf8 -NoNewline
            Write-Output "Set Windows Terminal default font to $font (backup: $wt.bak)"
        }
    } else {
        Write-Warning "No profiles.defaults block in Windows Terminal settings. Set the font to '$font' yourself."
    }
} else {
    Write-Warning "Windows Terminal settings.json not found. Set the terminal font to '$font' yourself."
}
exit 0
