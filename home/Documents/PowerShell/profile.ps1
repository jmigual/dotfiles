# If initialization is slow try the following commands on a VS Studio Developer PowerShell terminal:
# $env:PATH = [Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()
# [AppDomain]::CurrentDomain.GetAssemblies() | ForEach-Object {
#     $path = $_.Location
#     if ($path) { 
#         $name = Split-Path $path -Leaf
#         Write-Host -ForegroundColor Yellow "`r`nRunning ngen.exe on '$name'"
#         ngen.exe install $path /nologo
#     }
# }

# Uncomment the following line to enable script debugging
# Set-PSDebug -Trace 2
# Set-TraceSource -Name "ParameterBinding" -Option ExecutionFlow -PSHost -ListenerOption "DateTime"

# Enable some modules only if we are in an interactive session that supports them
if (($Host.Name -match "ConsoleHost") -and ($PSVersionTable.PSVersion -ge [version]"6.0.0")) {
    # Cache starship's init script: generating it spawns starship twice per shell. Regenerated
    # whenever starship.exe is newer than the cache (e.g. after a scoop upgrade).
    if (Get-Command starship -ErrorAction SilentlyContinue) {
        $starshipInit = "$env:LOCALAPPDATA\starship\init.ps1"
        $starshipExe = Get-Item (Get-Command starship).Source
        if (-not (Test-Path $starshipInit) -or $starshipExe.LastWriteTime -gt (Get-Item $starshipInit).LastWriteTime) {
            New-Item -ItemType Directory -Force (Split-Path $starshipInit) | Out-Null
            starship init powershell --print-full-init | Set-Content $starshipInit
        }
        . $starshipInit
    }

    $psmodule = Import-Module PSReadLine -PassThru
    if ($psmodule) {
        # Shows navigable menu of all options when hitting Tab
        Set-PSReadlineKeyHandler -Key Tab -Function MenuComplete

        # Autocompletion for arrow keys
        Set-PSReadlineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadlineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key 'Ctrl+d' -Function DeleteCharOrExit

        # Check if version 2.1.0 or higher and PowerShell version higher than 7.2 as AcceptSuggestion 
        # was added in that version
        if (($psmodule | Where-Object { $_.Version -ge [version]"2.1.0" }) -and 
            ($PSVersionTable.PSVersion -ge [version]"7.2")) {
            # Allow plugins prediction
            Set-PSReadLineOption -PredictionSource HistoryAndPlugin
            
            # Accept suggestions
            Set-PSReadlineKeyHandler -Key "Ctrl+f" -Function AcceptSuggestion
            Set-PSReadlineKeyHandler -Key "Alt+f" -Function AcceptNextSuggestionWord
        }
    }

    # PSFzf takes ~200 ms to import, so it loads on the first Tab/Ctrl+t/Ctrl+r instead.
    # Once loaded, its own bindings replace these; without PSFzf the defaults remain.
    function Import-PsFzfOnDemand {
        if (Get-Module PSFzf) { return $true }
        if (-not (Import-Module PSFzf -Global -PassThru -ErrorAction SilentlyContinue)) { return $false }
        Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
        Set-PSReadLineKeyHandler -Key Tab -ScriptBlock { Invoke-FzfTabCompletion }
        return $true
    }
    Set-PSReadLineKeyHandler -Key Tab -ScriptBlock {
        if (Import-PsFzfOnDemand) { Invoke-FzfTabCompletion } else { [Microsoft.PowerShell.PSConsoleReadLine]::MenuComplete() }
    }
    Set-PSReadLineKeyHandler -Key 'Ctrl+t' -ScriptBlock {
        if (Import-PsFzfOnDemand) { Invoke-FzfPsReadlineHandlerProvider }
    }
    Set-PSReadLineKeyHandler -Key 'Ctrl+r' -ScriptBlock {
        if (Import-PsFzfOnDemand) { Invoke-FzfPsReadlineHandlerHistory } else { [Microsoft.PowerShell.PSConsoleReadLine]::ReverseSearchHistory() }
    }

    Import-Module git-aliases -DisableNameChecking -ErrorAction SilentlyContinue
    Import-Module CompletionPredictor -ErrorAction SilentlyContinue

}

# VSCode shell integration
# if ($env:TERM_PROGRAM -eq "vscode") { . "$(code --locate-shell-integration-path pwsh)" }

# Useful shortcuts for traversing directories
function .. { 
    if ($args.Count -gt 0) {
        Set-Location ..\$args
    }
    else {
        Set-Location ..
    }
}
function ... { Set-Location ..\.. }
function .... { Set-Location ..\..\.. }
function cd.. { Set-Location .. }
function cd... { Set-Location ..\.. }
function cd.... { Set-Location ..\..\.. }

function open {
    if ($args.Count -gt 0) {
        Invoke-Item $args
    }
    else {
        Invoke-Item .
    }
}

# Compute file hashes - useful for checking successful downloads 
function md5 { Get-FileHash -Algorithm MD5 $args }
function sha1 { Get-FileHash -Algorithm SHA1 $args }
function sha256 { Get-FileHash -Algorithm SHA256 $args }

# Drive shortcuts
function HKLM: { Set-Location HKLM: }
function HKCU: { Set-Location HKCU: }
function Env: { Set-Location Env: }

# Creates drive shortcut for Work Folders, if current user account is using it
function pj {
    if ($args.Count -eq 0) {
        Set-Location "$env:USERPROFILE\Projects\"
        return;
    }

    # Check if the fd command is in the path
    $fdpath = Get-Command fd -ErrorAction SilentlyContinue
    if ($fdpath) {
        $projects = fd --type=d --max-depth=4 $args "$env:USERPROFILE\Projects"
        $projectObjects = $projects | ForEach-Object {
            [PSCustomObject]@{
                Path  = $_
                Depth = ($_.Split([System.IO.Path]::DirectorySeparatorChar).Length)
                Len   = $_.Length
            }
        } | Sort-Object Depth, Len
        $project = $projectObjects | Select-Object -First 1
        if ($project) {
            Set-Location $project.Path
            return
        }
    }

    if (-not (Test-Path "$env:USERPROFILE\Projects\$args")) {
        Write-Host "Project $args not found in $env:USERPROFILE\Projects"
        return;
    }
    Set-Location "$env:USERPROFILE\Projects\$args"
}

# Does the the rough equivalent of dir /s /b. For example, dirs *.png is dir /s /b *.png
function dirs {
    if ($args.Count -gt 0) {
        Get-ChildItem -Recurse -Include "$args" | Foreach-Object FullName
    }
    else {
        Get-ChildItem -Recurse | Foreach-Object FullName
    }
}

function path {
    $env:PATH -split ";"
}

function doco {
    docker compose $args
}

function bell {
    Write-Output "`a"
}

function Reset-Terminal {
    [Console]::Write("`ec")
}

# Check if the lsd command is defined and replace ls with it
$lsdpath = Get-Command lsd -ErrorAction SilentlyContinue
if ($lsdpath) {
    Remove-Alias -Name ls -ErrorAction SilentlyContinue
    Set-Alias -Name ls -Value lsd

    function ll {
        lsd -lh $args
    }

    function la {
        lsd -lah $args
    }

    function lt {
        lsd --tree --depth 3 $args
    }
}

if (Get-Command "mise" -ErrorAction SilentlyContinue) {
    mise activate pwsh | Out-String | Invoke-Expression
}
