function f
    set -l target .
    if test (count $argv) -gt 0
        set target $argv[1]
    end
    open -a Finder -- "$target"
end

if command -sq arch
    function x64
        exec arch -arch x86_64 fish --login
    end

    function a64
        exec arch -arch arm64e fish --login
    end
end

alias preview='open -a Preview'
alias skim='open -a Skim'
alias updatedb='/usr/libexec/locate.updatedb'
alias wireshark='open -n /Applications/Wireshark.app'

# macOS cannot start the terminal emulator from the CLI, so plain launches go
# through `open`. `--latte` starts a separate instance with the Catppuccin
# Latte theme and exports the flavour for fish and the tools it themes.
# Helper actions (`+list-themes`, `+show-config`, ...) still run the bundled
# binary directly.
function ghostty --description 'Open Ghostty, or a Catppuccin Latte instance with --latte'
    set -l ghostty_app /Applications/Ghostty.app
    if not test -d "$ghostty_app"
        set ghostty_app "$HOME/Applications/Ghostty.app"
    end
    if not test -d "$ghostty_app"
        echo 'ghostty: Ghostty.app not found' >&2
        return 1
    end

    if contains -- --latte $argv
        set -l args (string match -v -- --latte $argv)
        command open -na "$ghostty_app" --args \
            --theme=catppuccin-latte.conf \
            --env=DOTFILES_CATPPUCCIN_FLAVOUR=latte \
            $args
        return $status
    end

    if string match -qr '^\+' -- "$argv[1]"
        exec "$ghostty_app/Contents/MacOS/ghostty" $argv
    end

    command open -na "$ghostty_app" --args $argv
end

function update-aws-session-token
    sesstok (op item get soracom-aws-organization-jp --otp) -s -p $argv
end

function tamausi
    figlet tamasui | cowsay -n -d
end
