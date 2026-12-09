# PixeliaOS PC day: Windows setup
# Run in PowerShell (not as admin; Windows asks for permission when an installer needs it):
#   irm https://raw.githubusercontent.com/redhairss/pixeliaos/main/windows/setup.ps1 | iex
# Safe to run again: anything already installed is skipped.

function Invoke-PixeliaWindowsSetup {
    $apps = @(
        @{ Id = 'Anthropic.Claude';          Name = 'Claude desktop app' },
        @{ Id = 'Anthropic.ClaudeCode';      Name = 'Claude Code' },
        @{ Id = 'Git.Git';                   Name = 'Git' },
        @{ Id = 'GitHub.cli';                Name = 'GitHub CLI' },
        @{ Id = 'OpenJS.NodeJS.LTS';         Name = 'Node.js LTS' },
        @{ Id = 'Python.Python.3.13';        Name = 'Python 3.13' },
        @{ Id = 'astral-sh.uv';              Name = 'uv' },
        @{ Id = 'Gyan.FFmpeg';               Name = 'ffmpeg' },
        @{ Id = 'Google.Chrome';             Name = 'Chrome (for Claude in Chrome)' },
        @{ Id = 'Valve.Steam';               Name = 'Steam' },
        @{ Id = 'Discord.Discord';           Name = 'Discord' },
        @{ Id = 'OBSProject.OBSStudio';      Name = 'OBS Studio' },
        @{ Id = 'Obsidian.Obsidian';         Name = 'Obsidian' },
        @{ Id = 'BlenderFoundation.Blender'; Name = 'Blender' },
        @{ Id = 'KDE.Krita';                 Name = 'Krita' },
        @{ Id = 'ItchIo.Itch';               Name = 'itch.io app' },
        @{ Id = 'Bitwarden.Bitwarden';       Name = 'Bitwarden' },
        @{ Id = 'Fedora.FedoraMediaWriter';  Name = 'Fedora Media Writer (for the Bazzite USB)' }
    )

    Write-Host ''
    Write-Host 'PIXELIA' -ForegroundColor Cyan -NoNewline
    Write-Host 'OS  PC day: Windows setup'
    Write-Host ''

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host 'winget is missing. Open the Microsoft Store, update "App Installer", then run this again.' -ForegroundColor Yellow
        return
    }

    Write-Host '0. Refreshing the winget app list' -ForegroundColor Cyan
    winget source update --disable-interactivity | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Host '   winget source update failed. In an admin terminal run: winget source reset --force   then run this script again.' -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host '1. Making the GameDev folders' -ForegroundColor Cyan
    foreach ($dir in 'C:\GameDev\Projects', 'C:\GameDev\Vaults', 'C:\GameDev\Tools') {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Write-Host "   OK  $dir"
    }

    Write-Host ''
    Write-Host "2. Installing $($apps.Count) apps (this takes a while; keep this window open)" -ForegroundColor Cyan
    $results = @()
    foreach ($app in $apps) {
        winget list --id $app.Id --exact --source winget --accept-source-agreements *> $null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "   OK  $($app.Name) (already installed)"
            $results += [pscustomobject]@{ App = $app.Name; Result = 'already installed' }
            continue
        }
        Write-Host "   ... $($app.Name)"
        $out = winget install --id $app.Id --exact --source winget --silent --disable-interactivity --accept-package-agreements --accept-source-agreements 2>&1 | Out-String
        if ($LASTEXITCODE -eq 0 -or $out -match 'already installed') {
            Write-Host "   OK  $($app.Name)" -ForegroundColor Green
            $results += [pscustomobject]@{ App = $app.Name; Result = 'installed' }
        } else {
            Write-Host "   !!  $($app.Name) failed (code $LASTEXITCODE)" -ForegroundColor Yellow
            $reason = ($out -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -Last 3) -join ' / '
            Write-Host "       $reason" -ForegroundColor DarkYellow
            $results += [pscustomobject]@{ App = $app.Name; Result = "FAILED ($LASTEXITCODE)" }
        }
    }

    Write-Host ''
    Write-Host 'Summary' -ForegroundColor Cyan
    $results | Format-Table -AutoSize | Out-Host

    Write-Host 'Still to do by hand:' -ForegroundColor Cyan
    Write-Host '   - NVIDIA app and driver: nvidia.com/en-us/software/nvidia-app'
    Write-Host '   - Godot: install the SAME version your projects use, plus export templates'
    Write-Host '   - Aseprite: install it through Steam (or wherever you bought it)'
    Write-Host '   - Restart the PC once so Git, Node, Python and uv show up in new terminals'
    Write-Host '   - Git LFS comes with Git for Windows: after the restart, check with  git lfs version'
    Write-Host ''
}

Invoke-PixeliaWindowsSetup
