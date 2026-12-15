# Fish config
# Note: Fish variables are block scoped. If you want to set one conditionally, you must first declare it outside the block it's being set in.
# https://stackoverflow.com/a/53685510

# Check if this shell is interactive and should echo (e.g. user controlled) or if it's a script that invoked fish and shouldn't echo.
# https://unix.stackexchange.com/a/278650
function shouldEcho -d "Checks if this script should echo, i.e. it's running as part of the user's shell and not as another script."
    return (status --is-interactive)
end

# Check if running on WSL, Linux or Mac
# https://stackoverflow.com/a/38859331
function isWindows
    if test -f /proc/version
        switch (cat /proc/version)
            case "*Microsoft*" "*microsoft-standard-WSL*"
                return 0
        end
    end
    return 1
end

function isMac
    if test (uname -s) = "Darwin"
        return 0
    end
    return 1
end

if isMac
    # This is used by tools like sops
    set -x XDG_CONFIG_HOME "$HOME/.config"
end

# Custom aliases, functions and abbreviations
set -x r ~/repos
set -x sdh "$r/sdh/Books/SDH/Projects"
set -x sb "$r/sdh/Books/ShopifyBilling/ShopifyBilling"
set dotfiles "$HOME/.config/lnk"

alias cat 'bat'
alias gd 'git diff'
alias gdc 'git diff --cached'
alias gap 'git add -p'
alias ls 'eza -ha -F --group-directories-first'
alias ll 'eza -lhFa --group-directories-first --no-permissions --no-user --no-time --git'
# rot13 cipher; usage: echo "hello world" | rot13
alias rot13 "tr 'A-Za-z' 'N-ZA-Mn-za-m'"
alias yt yt-dlp
alias reload "source ~/.config/fish/config.fish"
alias resource " source ~/.config/fish/config.fish; and source ~/.config/fish/env.fish; and echo 'Done!'"

if test "$WSL_running" = true
    set -x u '/mnt/c/Users/nozzlegear'
	set -x r ~/repos
    alias clip 'clip.exe'

    function numlock -d "Toggles numlock on Windows via PowerShell"
        powershell.exe -C "\$wsh = New-Object -ComObject WScript.Shell; \$wsh.SendKeys('{NUMLOCK}')"
    end

    function capslock -d "Toggles capslock on Windows via PowerShell"
        powershell.exe -C "\$wsh = New-Object -ComObject WScript.Shell; \$wsh.SendKeys('{CAPSLOCK}')"
    end
else if isMac
    alias paste 'pbpaste'
    alias vlc "/Applications/VLC.app/Contents/MacOS/VLC"
    alias rider "/Applications/Rider.app/Contents/MacOS/rider"
    alias audacity "/Applications/Audacity.app/Contents/MacOS/Audacity"
    alias webstorm "$HOME/Applications/WebStorm.app/Contents/MacOS/webstorm"
    alias fleet "$HOME/Applications/Fleet.app/Contents/MacOS/fleet"
    # Set $i to the iCloud directory
    set -x i "$HOME/Library/Mobile Documents/com~apple~CloudDocs"
    # Use SecretAgent ssh agent
    if not set -q SSH_AUTH_SOCK
        set -x SSH_AUTH_SOCK "$HOME/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/socket.ssh"
    end
else
    alias clip 'xsel --clipboard'
end

# Set path to include things like dotnet tools
# https://github.com/fish-shell/fish-shell/issues/527
#set -gx PATH ~/.dotnet ~/.dotnet/tools ~/.local/bin ~/.yarn/bin $PATH ~/.cargo/bin
set -gx PATH ~/.local/bin ~/.yarn/bin $PATH ~/.cargo/bin ~/.dotnet/tools

# Add homebrew shellenv on mac
if isMac
    eval "$(/opt/homebrew/bin/brew shellenv)"
    # Add the homebrew version of Ruby to path, so it comes before the default macos version
    fish_add_path /opt/homebrew/opt/ruby/bin
    # Disable Homebrew's annoyingly verbose hints about what it's doing
    set -x HOMEBREW_NO_ENV_HINTS 1
end

# yt-dlp should be used instead of youtube-dl
if command -q youtube-dl
   and shouldEcho
    set_color yellow
    echo "It looks like youtube-dl is installed, which is frequently out of date compared to other projects that wrap it. You should install yt-dlp instead:"
    set_color normal
    echo "https://github.com/Homebrew/homebrew-core/pull/126066"
else
    function youtube-dl -d "A no-op function which reminds the user that youtube-dl is not installed."
        set_color red
        echo "You do not have youtube-dl installed. You are most likely using yt-dlp, which is aliased to `yt`."
        set_color normal
        return 1
    end
end

# Docker port stuff
if test "$WSL_running" = true
    set -gx DOCKER_HOST 'tcp://localhost:2375'
end

# env variables
if not test -f ~/.config/fish/env.fish
    touch ~/.config/fish/env.fish
end
source ~/.config/fish/env.fish

# Load all abbreviations
if test -d ~/.config/fish/abbreviations/
    for file in ~/.config/fish/abbreviations/*.fish
        source $file
    end
end

# Point CurseBreaker to the wow retail directory
# https://github.com/AcidWeb/CurseBreaker
if isWindows
    set -gx CURSEBREAKER_PATH "/mnt/c/Program Files (x86)/World of Warcraft/_retail_"
else if isMac
    set -gx CURSEBREAKER_PATH "/Applications/World of Warcraft/_retail_"
else
    set -gx CURSEBREAKER_PATH "/home/nozzlegear/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_retail_"
end

# Dotnet stuff
set -x ASPNETCORE_ENVIRONMENT "Development"
# Prevent dotnet watch from opening browser windows
set -x DOTNET_WATCH_SUPPRESS_LAUNCH_BROWSER 1
# Turn off the msbuild logger, which causes input lag on iTerm2
set -x MSBUILDTERMINALLOGGER "off"

# Telemetry opt out
set -gx DO_NOT_TRACK 1
set -gx DOTNET_CLI_TELEMETRY_OPTOUT 1
set -gx ASTRO_TELEMETRY_DISABLED 1
# Turn off Shopify CLI analytics: https://shopify.dev/docs/apps/tools/cli#usage-reporting
set -gx SHOPIFY_CLI_NO_ANALYTICS 1

# Set preferred text editor to vim
set -gx EDITOR nvim
# Use neovim for manpages (nvim "+:help ft-man-plugin")
set -gx MANPAGER "nvim +Man!"
set -gx MANWIDTH "999"

# Fix gpg stuff
set -gx GPG_TTY (tty)
set -gx PINENTRY_USER_DATA "USE_CURSES=0"

# Set fuzzyfinder (:FZF in vim) to use ripgrep and ignore any files in .gitignore file
set -gx FZF_DEFAULT_COMMAND 'rg --files --ignore-vcs --hidden'

# Ripgrep's config file
set -gx RIPGREP_CONFIG_PATH "$HOME/.config/.ripgreprc"

# Sops key file
set -x SOPS_AGE_SSH_PRIVATE_KEY_FILE "$HOME/.config/sops/age/keys.txt"

# Node
set -x NODE_ENV "development"

# Deno
set -x DENO_INSTALL ~/.deno

# Turn off Shopify CLI analytics: https://shopify.dev/docs/apps/tools/cli#usage-reporting
set -x SHOPIFY_CLI_NO_ANALYTICS 1

# Ripgrep
set -x RIPGREP_CONFIG_PATH "$HOME/.config/.ripgreprc"

# Solarized dircolors from the Dracula theme for gnome terminal
if command -q dircolors
    and test -f ~/repos/gnome-terminal/dircolors
    eval (dircolors ~/repos/gnome-terminal/dircolors | head -n 1 | sed 's/^LS_COLORS=/set -x LS_COLORS /;s/;$//')
end

# Use starship prompt
# https://starship.rs
#eval (starship init fish)

test -e {$HOME}/.iterm2_shell_integration.fish ; and source {$HOME}/.iterm2_shell_integration.fish
test -e {$HOME}/.swiftly/env.fish ; and source {$HOME}/.swiftly/env.fish

# Added by LM Studio CLI (lms)
set -gx PATH $PATH /Users/nozzlegear/.lmstudio/bin
# End of LM Studio CLI section

# pnpm
set -gx PNPM_HOME "/Users/nozzlegear/Library/pnpm"
if not string match -q -- "$PNPM_HOME/bin" $PATH
  set -gx PATH "$PNPM_HOME/bin" $PATH
end
# pnpm end

# Homebrew Bundle: use the global Brewfile managed by lnk
set -gx HOMEBREW_BUNDLE_FILE "$HOME/.Brewfile"
