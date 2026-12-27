# Wandering Home Directory - Voice Vault
# https://wanderinghome.directory/info/voice-vault
#
# A simple tool to save X (Twitter) Spaces to your computer as MP3 files,
# including community-gated Spaces (when you provide your cookies).
#
# Two ways to use this:
#   1. Double-click "Run Voice Vault.bat" - the guided, interactive version.
#   2. From PowerShell, call directly:
#        .\voice-vault.ps1 -Url "https://x.com/i/spaces/XXX"
#        .\voice-vault.ps1 -UrlFile urls.txt
#
# Everything happens locally on your computer. Nothing is sent to anyone.

param(
    [Parameter(Mandatory=$false)][string]$Url,
    [Parameter(Mandatory=$false)][string]$UrlFile
)

$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

# Anchor every path to where this script lives, not the user's current directory.
$KitRoot      = Split-Path -Parent $MyInvocation.MyCommand.Path
$YtDlp        = Join-Path $KitRoot 'yt-dlp.exe'
$Ffmpeg       = Join-Path $KitRoot 'ffmpeg.exe'
$CookiesFile  = Join-Path $KitRoot 'x-cookies.txt'
$OutputDir    = Join-Path $KitRoot 'rescued-spaces'
$LogDir       = Join-Path $KitRoot 'logs'

if (-not (Test-Path $OutputDir)) { New-Item -ItemType Directory -Path $OutputDir | Out-Null }
if (-not (Test-Path $LogDir))    { New-Item -ItemType Directory -Path $LogDir | Out-Null }

# Add the kit folder to PATH so yt-dlp can find ffmpeg.
$env:PATH = "$KitRoot;$env:PATH"

# ============================================================================
# Helpers
# ============================================================================

function Show-Banner {
    Write-Host ''
    Write-Host '================================================================' -ForegroundColor Cyan
    Write-Host '   Wandering Home Directory - Voice Vault' -ForegroundColor Cyan
    Write-Host '   Save X Spaces to your computer before they vanish.' -ForegroundColor Cyan
    Write-Host '================================================================' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  Everything happens on YOUR computer. We do not see anything.' -ForegroundColor DarkGray
    Write-Host '  Need help? https://wanderinghome.directory/info/voice-vault' -ForegroundColor DarkGray
    Write-Host ''
}

function Wait-Keypress {
    param([string]$Message = 'Press any key to continue...')
    Write-Host ''
    Write-Host $Message -ForegroundColor Yellow
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    Write-Host ''
}

function Show-Step {
    param([string]$Title)
    Write-Host ''
    Write-Host "  >> $Title" -ForegroundColor Green
    Write-Host '  ----------------------------------------------------------------' -ForegroundColor DarkGray
}

function Show-OK    { param($m) Write-Host "     OK  $m" -ForegroundColor Green }
function Show-Miss  { param($m) Write-Host "     -   $m" -ForegroundColor Yellow }
function Show-Fail  { param($m) Write-Host "     X   $m" -ForegroundColor Red }
function Show-Info  { param($m) Write-Host "     i   $m" -ForegroundColor Cyan }

# ============================================================================
# Setup checks - is yt-dlp here, is ffmpeg here, is cookies file here
# ============================================================================

function Test-WriteAccess {
    $testFile = Join-Path $KitRoot '.write-test'
    try {
        'ok' | Set-Content -LiteralPath $testFile -Encoding UTF8 -ErrorAction Stop
        Remove-Item -LiteralPath $testFile -ErrorAction SilentlyContinue
        return @{ OK = $true; Error = $null }
    } catch {
        return @{ OK = $false; Error = $_.Exception.Message }
    }
}

function Run-WriteAccessHelp {
    Write-Host ''
    Write-Host '  PROBLEM: This kit cannot write files to its own folder.' -ForegroundColor Red
    Write-Host '  This is almost always Windows Defender Controlled Folder Access (CFA),' -ForegroundColor Red
    Write-Host '  a ransomware-protection feature that blocks unknown programs from' -ForegroundColor Red
    Write-Host '  modifying files in protected folders (like Documents and OneDrive).' -ForegroundColor Red
    Write-Host ''
    Write-Host '  Heres how to fix it:' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  1. Press the Windows key, type "Windows Security", press Enter.' -ForegroundColor White
    Write-Host '  2. Click "Virus & threat protection" (left side).' -ForegroundColor White
    Write-Host '  3. Scroll to "Ransomware protection" and click "Manage ransomware protection".' -ForegroundColor White
    Write-Host '  4. Click "Allow an app through Controlled folder access".' -ForegroundColor White
    Write-Host '  5. If Windows asks for permission, click Yes.' -ForegroundColor White
    Write-Host '  6. Click "+ Add an allowed app" -> "Browse all apps".' -ForegroundColor White
    Write-Host '  7. Add each of these one at a time:' -ForegroundColor White
    Write-Host '       C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -ForegroundColor Cyan
    Write-Host "       $YtDlp" -ForegroundColor Cyan
    Write-Host "       $Ffmpeg" -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  After adding them, come back here and press a key to retry.' -ForegroundColor Yellow
    Wait-Keypress 'Press any key after youve added the apps (or to skip and try anyway)...'
}

function Test-Setup {
    Show-Step 'Checking your setup'
    $result = @{
        WriteOk       = $false
        YtDlpPresent  = $false
        FfmpegPresent = $false
        CookiesPresent= $false
    }

    $w = Test-WriteAccess
    if ($w.OK) {
        Show-OK 'Can write files to this folder.'
        $result.WriteOk = $true
    } else {
        Show-Fail 'CANNOT write files here. Windows Defender is probably blocking us.'
        Run-WriteAccessHelp
        $w = Test-WriteAccess
        if ($w.OK) {
            Show-OK 'Can write files now.'
            $result.WriteOk = $true
        } else {
            Show-Fail 'Still cant write. Continuing anyway, but the kit may fail later.'
        }
    }

    if (Test-Path $YtDlp)   { Show-OK 'yt-dlp.exe is here.';   $result.YtDlpPresent  = $true }
    else                    { Show-Miss 'yt-dlp.exe is missing.' }

    if (Test-Path $Ffmpeg)  { Show-OK 'ffmpeg.exe is here.';   $result.FfmpegPresent = $true }
    else                    { Show-Miss 'ffmpeg.exe is missing.' }

    if (Test-Path $CookiesFile) {
        Show-OK 'x-cookies.txt is here (needed for community-gated Spaces).'
        $result.CookiesPresent = $true
    } else {
        Show-Miss 'x-cookies.txt is missing (only needed for community Spaces).'
    }

    return $result
}

function Open-UrlInBrowser {
    param([string]$Url)
    try { Start-Process $Url } catch {
        Show-Fail "Couldn't open browser automatically. Please open this URL yourself: $Url"
    }
}

function Move-DownloadedFile {
    param([string]$FileName, [string]$Destination)
    $candidate = Join-Path $env:USERPROFILE "Downloads\$FileName"
    if (Test-Path $candidate) {
        try {
            Move-Item -LiteralPath $candidate -Destination $Destination -Force
            return $true
        } catch {
            Show-Fail "Couldn't move $candidate. Please move it manually."
            return $false
        }
    }
    return $false
}

function Install-YtDlp {
    Show-Step 'Setting up yt-dlp (the program that grabs the audio)'
    Show-Info 'I am opening the yt-dlp download page in your browser.'
    Show-Info 'When the page opens, scroll down to "Assets" and click yt-dlp.exe to download it.'
    Open-UrlInBrowser 'https://github.com/yt-dlp/yt-dlp/releases/latest'
    Wait-Keypress 'Press any key AFTER yt-dlp.exe has finished downloading...'

    if (Move-DownloadedFile -FileName 'yt-dlp.exe' -Destination $YtDlp) {
        Show-OK 'Moved yt-dlp.exe into the kit folder for you.'
    } elseif (Test-Path $YtDlp) {
        Show-OK 'yt-dlp.exe is now in place.'
    } else {
        Show-Fail "I could not find yt-dlp.exe automatically. Please move it manually into:"
        Show-Info $KitRoot
        Wait-Keypress 'Press any key once you have placed yt-dlp.exe in the kit folder...'
    }
}

function Install-Ffmpeg {
    Show-Step 'Setting up ffmpeg (joins audio chunks into one MP3)'
    Show-Info 'I am opening the ffmpeg download page in your browser.'
    Show-Info 'Download the "release essentials" build (gyan.dev). It is a .7z or .zip file.'
    Show-Info 'After downloading, unzip it. Inside, find ffmpeg.exe (usually in a "bin" folder).'
    Show-Info 'Move ffmpeg.exe into THIS kit folder.'
    Open-UrlInBrowser 'https://www.gyan.dev/ffmpeg/builds/'
    Wait-Keypress 'Press any key once ffmpeg.exe is in the kit folder...'
    if (Test-Path $Ffmpeg) {
        Show-OK 'ffmpeg.exe is in place.'
    } else {
        Show-Fail "Can not find ffmpeg.exe yet in the kit folder. Public Spaces may still work; community Spaces probably will not."
    }
}

function Install-Cookies {
    Show-Step 'Setting up cookies (needed for community-gated Spaces)'
    Write-Host '  Community Spaces require you to be logged into X to download them.' -ForegroundColor White
    Write-Host '  We use a Chrome extension to export your X login session into a small file.' -ForegroundColor White
    Write-Host '  The file stays on your computer; we are never sent it.' -ForegroundColor White
    Write-Host ''
    Show-Info '1. I am opening the Chrome Web Store page for "Get cookies.txt LOCALLY" by Rainable.'
    Open-UrlInBrowser 'https://chromewebstore.google.com/detail/get-cookiestxt-locally/cclelndahbckbenkjhflpdbgdldlbecc'
    Show-Info '2. Click "Add to Chrome" and confirm.'
    Show-Info '3. In Chrome, visit x.com and make sure you are LOGGED IN with the account that has access to the communities you want to rescue.'
    Show-Info '4. Click the puzzle-piece icon in Chromes top-right corner, then click "Get cookies.txt LOCALLY".'
    Show-Info '5. Click "Export" or "Export As", and save the file as x-cookies.txt into this kit folder:'
    Show-Info "   $KitRoot"
    Wait-Keypress 'Press any key after you have saved x-cookies.txt into the kit folder...'
    if (Test-Path $CookiesFile) {
        Show-OK 'x-cookies.txt is in place. Community-gated Spaces should work now.'
    } else {
        Show-Fail 'Can not find x-cookies.txt yet. Public Spaces will still work without it.'
    }
}

function Run-GuidedSetup {
    param($Setup)
    Write-Host ''
    Write-Host '  Some pieces are missing. Lets get them in place.' -ForegroundColor Yellow
    Write-Host '  This is one-time setup. After this, future rescues are 10 seconds.' -ForegroundColor White
    Write-Host ''
    if (-not $Setup.YtDlpPresent)  { Install-YtDlp }
    if (-not $Setup.FfmpegPresent) { Install-Ffmpeg }
    if (-not $Setup.CookiesPresent) {
        Write-Host ''
        $answer = Read-Host '  Will you be rescuing community-gated Spaces? (y/n)'
        if ($answer -match '^[Yy]') { Install-Cookies }
        else { Show-Info 'Skipping cookies setup. You can add x-cookies.txt later if you need community Spaces.' }
    }
}

# ============================================================================
# The actual download
# ============================================================================

function Download-Space {
    param([string]$Url)

    if (-not (Test-Path $YtDlp))  { Show-Fail 'yt-dlp.exe missing - run setup first.'; return $false }
    if (-not (Test-Path $Ffmpeg)) { Show-Fail 'ffmpeg.exe missing - run setup first.'; return $false }

    if (-not $Url -or $Url -notmatch 'spaces/') {
        Show-Fail 'That does not look like a Space URL. It should look like https://x.com/i/spaces/...'
        return $false
    }

    $stamp = Get-Date -Format 'yyyy-MM-dd-HHmmss'
    $logPath = Join-Path $LogDir "rescue-$stamp.log"
    $outputTemplate = Join-Path $OutputDir '%(upload_date>%Y-%m-%d)s-%(title).100s.%(ext)s'

    $args = @(
        $Url,
        '-o', $outputTemplate,
        '--no-playlist',
        '--no-overwrites',
        '--retries', '3',
        '-x',
        '--audio-format', 'mp3',
        '--audio-quality', '0'
    )
    if (Test-Path $CookiesFile) {
        $args += @('--cookies', $CookiesFile)
        Show-Info 'Using cookies file (supports community Spaces).'
    } else {
        Show-Info 'No cookies file found - will only work for public Spaces.'
    }

    Show-Step "Downloading: $Url"
    Show-Info 'This can take a few minutes. Audio chunks are streaming...'
    "=== rescue $stamp ===" | Set-Content -LiteralPath $logPath -Encoding UTF8
    & $YtDlp @args 2>&1 | Tee-Object -FilePath $logPath -Append | ForEach-Object { Write-Host "    $_" }

    if ($LASTEXITCODE -eq 0) {
        $latest = Get-ChildItem -Path $OutputDir -Filter '*.mp3' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        Write-Host ''
        Show-OK 'Download complete!'
        if ($latest) {
            Show-Info "Your MP3: $($latest.FullName)"
            Show-Info ("Size: {0:N1} MB" -f ($latest.Length / 1MB))
        }
        return $true
    } else {
        Write-Host ''
        Show-Fail 'Download failed. Check the log file for details:'
        Show-Info $logPath
        Write-Host ''
        Write-Host '  Common reasons it fails:' -ForegroundColor Yellow
        Write-Host '    - The Space is older than 30 days. X has deleted the audio.' -ForegroundColor White
        Write-Host '    - The Space is in a community you are not a member of.' -ForegroundColor White
        Write-Host '    - Your x-cookies.txt is expired (re-export it from Chrome and try again).' -ForegroundColor White
        Write-Host '    - The Space URL is wrong - double-check by opening it in your browser.' -ForegroundColor White
        return $false
    }
}

function Download-FromFile {
    param([string]$Path)
    if (-not (Test-Path $Path)) {
        Show-Fail "Can not find file: $Path"
        return
    }
    $urls = Get-Content $Path | Where-Object { $_ -and $_ -notmatch '^\s*#' -and $_ -match 'spaces/' }
    if ($urls.Count -eq 0) {
        Show-Fail "No Space URLs found in that file. Make sure each line is a URL like https://x.com/i/spaces/..."
        return
    }
    Show-Info "Found $($urls.Count) URLs to rescue."
    $ok = 0; $fail = 0
    foreach ($u in $urls) {
        if (Download-Space $u.Trim()) { $ok++ } else { $fail++ }
    }
    Write-Host ''
    Show-Step "Batch complete: $ok succeeded, $fail failed."
}

# ============================================================================
# Outro - point users at the broader WHD beta (optional, no strings)
# ============================================================================

function Show-Outro {
    Write-Host ''
    Write-Host '================================================================' -ForegroundColor Cyan
    Write-Host '  Your rescued Spaces are saved in:' -ForegroundColor Cyan
    Write-Host "    $OutputDir" -ForegroundColor White
    Write-Host ''
    Write-Host '  This rescue kit is the FREE public preview of what we are' -ForegroundColor Yellow
    Write-Host '  building at Wandering Home Directory.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  The full WHD is in private beta. It includes:' -ForegroundColor White
    Write-Host '    - Permanent IPFS archive (your Spaces, undeletable)' -ForegroundColor White
    Write-Host '    - In-browser MP3 player for your archive' -ForegroundColor White
    Write-Host '    - Search, transcripts, and more' -ForegroundColor White
    Write-Host ''
    Write-Host '  Curious? Sign up for the WHD beta (optional, no strings on' -ForegroundColor White
    Write-Host '  this kit either way):' -ForegroundColor White
    Write-Host '    https://wanderinghome.directory/beta' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '================================================================' -ForegroundColor Cyan
    Write-Host ''
}

# ============================================================================
# Main interactive loop
# ============================================================================

function Show-Menu {
    Write-Host ''
    Write-Host '  What would you like to do?' -ForegroundColor Yellow
    Write-Host '    1. Save a single Space (paste a URL)' -ForegroundColor White
    Write-Host '    2. Save several Spaces (from urls.txt)' -ForegroundColor White
    Write-Host '    3. Re-run setup (check or update yt-dlp, ffmpeg, cookies)' -ForegroundColor White
    Write-Host '    4. Open the folder where my MP3s are saved' -ForegroundColor White
    Write-Host '    5. Help / FAQ' -ForegroundColor White
    Write-Host '    Q. Quit' -ForegroundColor White
    Write-Host ''
    return (Read-Host '  Choose').Trim()
}

function Show-Help {
    Write-Host ''
    Write-Host '  QUICK FAQ' -ForegroundColor Cyan
    Write-Host '  =========' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '  Q: Where do I find a Space URL?' -ForegroundColor Yellow
    Write-Host '  A: On X, open the Space, click the share icon, click "Copy link".' -ForegroundColor White
    Write-Host '     It should look like: https://x.com/i/spaces/1XxXxXxXxXxXx' -ForegroundColor White
    Write-Host ''
    Write-Host '  Q: My download failed. Why?' -ForegroundColor Yellow
    Write-Host '  A: Most common: the Space is more than 30 days old, X has deleted it.' -ForegroundColor White
    Write-Host '     Or: the Space is community-gated and you have not set up cookies yet.' -ForegroundColor White
    Write-Host '     Or: your cookies expired - re-export x-cookies.txt and try again.' -ForegroundColor White
    Write-Host ''
    Write-Host '  Q: Where do my MP3s go?' -ForegroundColor Yellow
    Write-Host "  A: $OutputDir" -ForegroundColor White
    Write-Host ''
    Write-Host '  Q: Is anything sent to anyone?' -ForegroundColor Yellow
    Write-Host '  A: No. This kit only talks to X (to download the Space) and runs' -ForegroundColor White
    Write-Host '     entirely on your computer. We never see your cookies, URLs, or MP3s.' -ForegroundColor White
    Write-Host ''
    Write-Host '  More help: https://wanderinghome.directory/info/voice-vault' -ForegroundColor Cyan
    Write-Host ''
}

# ============================================================================
# Entry point
# ============================================================================

Show-Banner

# Non-interactive mode for power users
if ($Url) {
    $setup = Test-Setup
    if (-not $setup.YtDlpPresent -or -not $setup.FfmpegPresent) {
        Show-Fail 'Setup incomplete. Run without arguments first to set up.'
        exit 1
    }
    if (Download-Space $Url) { Show-Outro; exit 0 } else { exit 1 }
}
if ($UrlFile) {
    $setup = Test-Setup
    if (-not $setup.YtDlpPresent -or -not $setup.FfmpegPresent) {
        Show-Fail 'Setup incomplete. Run without arguments first to set up.'
        exit 1
    }
    Download-FromFile $UrlFile
    Show-Outro
    exit 0
}

# Interactive mode
$setup = Test-Setup
if (-not ($setup.YtDlpPresent -and $setup.FfmpegPresent)) {
    Run-GuidedSetup -Setup $setup
    Write-Host ''
    $setup = Test-Setup
}

while ($true) {
    $choice = Show-Menu
    switch ($choice) {
        '1' {
            $u = (Read-Host '  Paste the Space URL').Trim()
            if ($u) { Download-Space $u | Out-Null } else { Show-Fail 'No URL given.' }
        }
        '2' {
            $f = Join-Path $KitRoot 'urls.txt'
            if (-not (Test-Path $f)) {
                Show-Fail "urls.txt is missing. Create a text file called urls.txt in the kit folder, paste one Space URL per line, then try again."
            } else {
                Download-FromFile $f
            }
        }
        '3' { Run-GuidedSetup -Setup (Test-Setup) }
        '4' {
            Show-Info "Opening: $OutputDir"
            Start-Process explorer.exe $OutputDir
        }
        '5' { Show-Help }
        { $_ -match '^[Qq]' } {
            Show-Outro
            Write-Host '  Thanks for rescuing Spaces. Save your voices.' -ForegroundColor Green
            Write-Host ''
            exit 0
        }
        default { Show-Fail 'Please type 1, 2, 3, 4, 5, or Q.' }
    }
}
