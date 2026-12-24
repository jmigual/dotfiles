# Environment variables to use gpg-agent with ssh on Windows
# Git over SSH fails when GIT_SSH points to a missing file.
$ssh = "C:\Program Files\OpenSSH\ssh.exe"
if (Test-Path $ssh) {
    [Environment]::SetEnvironmentVariable("GIT_SSH", $ssh, "User")
}

# Set XDG variables
[Environment]::SetEnvironmentVariable("XDG_CONFIG_HOME", "$env:USERPROFILE\.config", "User")
[Environment]::SetEnvironmentVariable("XDG_DATA_HOME", "$env:USERPROFILE\.local\share", "User")
[Environment]::SetEnvironmentVariable("XDG_CACHE_HOME", "$env:USERPROFILE\.cache", "User")
[Environment]::SetEnvironmentVariable("XDG_STATE_HOME", "$env:USERPROFILE\.local\state", "User")
