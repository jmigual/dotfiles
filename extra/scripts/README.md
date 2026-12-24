# Install scripts

How to run each install script, and how to get the same result by hand.
On a work computer (`work = true` in `chezmoi init`) chezmoi downloads nothing and skips the starship script, so do only the parts that IT allows.
Run the commands from the root of this repo (`chezmoi cd` opens it).

## Scripts chezmoi runs

These live in `home/`, and `chezmoi apply` runs them. Work mode skips the starship one.

### `run_once_starship_install.sh` (Linux)

Downloads the starship installer and puts `starship` in `~/.local/bin`. Without starship the shells use their default prompt.

- Run it: `sh home/run_once_starship_install.sh`
- By hand: install `starship` from a package manager that IT allows, for example `mise use -g starship`. It only has to be on `PATH`.

### `run_onchange_windows_variables.ps1` (Windows)

Sets the user environment variables `GIT_SSH` and `XDG_*`. It needs no admin rights.

- Run it: `pwsh home/run_onchange_windows_variables.ps1`
- `GIT_SSH` points to `C:\Program Files\OpenSSH\ssh.exe`, and is set only if that file exists. If you install OpenSSH later, run the script again by hand.

## Scripts to run by hand

chezmoi never runs the scripts in this folder.

| Script | What it does | How to run it |
| --- | --- | --- |
| `install_brew.sh` | Downloads and runs the Homebrew installer. Asks for `sudo`. | `bash extra/scripts/install_brew.sh` |
| `install_scoop.ps1` | Allows local PowerShell scripts for your user, then installs scoop, 7zip, git and starship. | `powershell -ExecutionPolicy Bypass -File extra/scripts/install_scoop.ps1` |
| `register_gpg_agent_task.ps1` | Adds a Windows logon task that starts gpg-agent. Needs Gpg4win. | `pwsh extra/scripts/register_gpg_agent_task.ps1` |
| `code_launch_distrobox.sh` | Starts VS Code inside a distrobox. | Copy it to a folder on the container's `PATH` |
| `distrobox_fd.sh` | Runs the host's Homebrew `fd` from a distrobox. | Copy it to the container's `PATH` as `fd` |

Do not use `-ExecutionPolicy Bypass` on a work computer without permission from IT.

## Other downloads that work mode skips

### zsh plugins

`.zshrc` loads them if they are present:

```sh
plugins=~/.local/share/shell/plugins
git clone --depth 1 --branch 0.8.0 https://github.com/zsh-users/zsh-syntax-highlighting "$plugins/zsh-syntax-highlighting"
git clone --depth 1 --branch v0.7.1 https://github.com/zsh-users/zsh-autosuggestions "$plugins/zsh-autosuggestions"
```

### WSL gpg/ssh relay

Connects WSL to the gpg-agent on Windows. It needs `socat`, `ss` and [`wsl2-ssh-pageant.exe`](https://github.com/BlackReloaded/wsl2-ssh-pageant/releases).

1. Put `wsl2-ssh-pageant.exe` in `~/.local/bin` and make it executable. If it is missing, the relay downloads the latest release itself.
2. Copy the relay. The next shell starts it:

    ```sh
    cp home/dot_local/share/shell/gpg-agent-relay2.* ~/.local/share/shell/
    ```

### AI tools

Work mode installs the Claude Code, Codex and Copilot config only for the tools you select in `chezmoi init`. It never installs the tools, their plugins or the `icm-architect` skill. See [LLMs](../../README.md#llms) for the personal setup.
