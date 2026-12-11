set -x PROJECTS_PATH "$HOME/Projects"

function up
    if test (count $argv) -gt 0
        set -f CDSTR ""
        for i in (seq 1 $argv[1])
            set CDSTR "$CDSTR../"
        end
        cd $CDSTR
    else
        cd ..
    end
end

function mkcd
    mkdir -p $argv && cd $argv
end

function extract
    if test -f $argv[1]
        switch $argv[1]
            case "*.tar.bz2"
                tar xjf $argv[1]
            case "*.tar.gz" "*.tgz"
                tar xzf $argv[1]
            case "*.tar.xz"
                tar xJf $argv[1]
            case "*.bz2"
                bunzip2 $argv[1] 
            case "*.rar"
                unrar x $argv[1] 
            case "*.gz"
                gunzip $argv[1] 
            case "*.tar"
                tar xvf $argv[1] 
            case "*.tbz2"
                tar xvjf $argv[1] 
            case "*.tgz"
                tar xvzf $argv[1] 
            case "*.zip"
                unzip $argv[1] 
            case "*.Z"
                uncompress $argv[1] 
            case "*.7z"
                7z x $argv[1] 
            case "*"
                echo "'$argv[1]' cannot be extracted via extract()" 
        end
    else
        echo "'$argv[1]' is not a valid file"
    end
end

function pj --description "Jump to a project"
    set -l argc (count $argv)

    if test $argc -gt 1
        echo "Usage: pj <project_name>"
        return 1
    end

    if test $argc -le 0
        cd "$PROJECTS_PATH"
        return 0
    end

    if command -q fd
        set -l projects (fd --type=d --max-depth=4 "$argv" "$PROJECTS_PATH")
        if test (count $projects) -gt 0
            # Sort by depth and minimum length in case of a tie and get the first one
            set -l project (for p in $projects
                set -l depth (count (string split '/' $p))
                set -l len (string length $p)
                echo "$depth $len $p"
            end | sort -k1,2n | awk 'NR==1 { print $3 }')
            
            cd $project
            return 0
        end
    end

    set -l target "$PROJECTS_PATH/$argv"
    if test -n "$target"
        cd "$target"
    else
        echo "No such project: $argv"
        return 1
    end
end

function __project_basenames --description "List of project basenames"
    if command -q fd
        set -l projects (fd --type=d --max-depth=3 . "$PROJECTS_PATH")
        if test (count $projects) -le 0
            return 0
        end
        
        set -l sorted_projects (for p in $projects
            set -l contains_files (ls -A "$p" 2> /dev/null)
            if test -z "$contains_files"
                continue
            end
        
            set -l depth (count (string split '/' $p))
            set -l len (string length $p)
            echo "$depth $len $p"
        end | sort -k1,2n | awk '{ print $3 }' | xargs -n1 basename)
        
        echo $sorted_projects
        return 0
    end
    
    set -l project_basenames
    for pp in $PROJECTS_PATH
        set -l contains_files (ls -A "$pp" 2> /dev/null)
        if test -n "$contains_files"
            for project in (ls -d "$pp"/*/)
                set -a project_basenames "$project_basenames" (basename $project)
            end
        end
    end
    echo $project_basenames
end

complete --command pj --no-files --arguments='(__project_basenames)' --keep-order

# Use fd (https://github.com/sharkdp/fd) instead of the default find
# command for listing path candidates.
# - The first argument to the function ($1) is the base path to start traversal
# - See the source code (completion.{bash,zsh}) for the details.
function _fzf_compgen_path
    fd --hidden --follow --exclude ".git" . "$1"
end

# Use fd to generate the list for directory completion
function _fzf_compgen_dir
    fd --type d --hidden --follow --exclude ".git" . "$1"
end

function gpg-mode-ssh
    # pinentry-qt also treats XDG_SESSION_TYPE=wayland as a display and then skips its curses fallback.
    systemctl --user unset-environment DISPLAY WAYLAND_DISPLAY XDG_SESSION_TYPE
    gpgconf --kill gpg-agent
    set -gx GPG_TTY (tty)
    env -u DISPLAY -u WAYLAND_DISPLAY -u XDG_SESSION_TYPE gpg-connect-agent updatestartuptty /bye
end

function gpg-mode-gui
    systemctl --user set-environment DISPLAY=:1 WAYLAND_DISPLAY=wayland-0 XDG_SESSION_TYPE=wayland
    gpgconf --kill gpg-agent
end

# Close hc's shared SSH connections; after a VPN drop they stay open but hang, so hc reports "unreachable".
function hc-reconnect
    for s in /run/user/(id -u)/herdr-core/ssh-*
        ssh -S $s -O exit _ 2>/dev/null
    end
end
