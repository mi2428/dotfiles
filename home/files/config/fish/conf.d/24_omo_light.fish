# macOS-only `omo --light` launcher.
#
# `--light` is a launcher flag, not an omo flag. It starts one Ghostty instance
# with the Latte theme and adds a fresh workspace to the shared `latte-main`
# Herdr server. `--light --isolated` creates an isolated
# `latte-<timestamp>-<pid>` server instead. Both use a config with the sidebar
# hidden from the first frame, and the Herdr server inherits
# DOTFILES_CATPPUCCIN_FLAVOUR=latte so panes created later stay light.
#
# This file is deployed only on Darwin through dotfiles.platform.fish.extraFiles.

if command -sq omo
    function omo --wraps omo --description "Run omo, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        set -l light 0
        set -l isolated 0
        set -l omo_args

        for arg in $argv
            switch $arg
                case --light
                    set light 1
                case --isolated
                    set isolated 1
                case '*'
                    set -a omo_args $arg
            end
        end

        if test "$light" -eq 0
            if test "$isolated" -eq 1
                echo "omo: --isolated requires --light" >&2
                return 2
            end
            command omo $argv
            return $status
        end

        if test "$isolated" -eq 1
            __dotfiles_launch_omo_light --isolated $omo_args
        else
            __dotfiles_launch_omo_light $omo_args
        end
    end
end

function __dotfiles_launch_omo_light --description "Launch a Latte Ghostty + Herdr workspace and run omo"
    set -l isolated 0
    if test (count $argv) -gt 0; and test "$argv[1]" = --isolated
        set isolated 1
        set -e argv[1]
    end

    set -l session latte-main
    if test "$isolated" -eq 1
        set -l stamp (date +%Y%m%d-%H%M%S)
        set session "latte-$stamp-$fish_pid"
    end
    set -l theme catppuccin-latte.conf
    set -l ghostty_app /Applications/Ghostty.app
    set -l cwd (pwd)
    set -l ready 0

    if not test -d "$ghostty_app"
        set ghostty_app "$HOME/Applications/Ghostty.app"
    end
    if not test -d "$ghostty_app"
        echo "omo: Ghostty.app not found" >&2
        return 1
    end
    if not command -sq herdr
        echo "omo: herdr not found in PATH" >&2
        return 1
    end
    if not command -sq jq
        echo "omo: jq is required for --light" >&2
        return 1
    end

    set -l herdr_bin (command -s herdr)
    if test -z "$herdr_bin"
        echo "omo: could not resolve the herdr executable" >&2
        return 1
    end
    set -l herdr_command (string join ' ' -- (string escape -- $herdr_bin --session $session))

    # Give the Herdr server a config copy with the sidebar hidden from its
    # first frame. The shared server keeps the config it started with.
    set -l cache_root "$HOME/.cache/dotfiles"
    if set -q XDG_CACHE_HOME
        set cache_root "$XDG_CACHE_HOME/dotfiles"
    end
    set -l latte_config "$cache_root/herdr-latte.toml"
    set -l source_config "$HOME/.config/herdr/config.toml"

    if not test -f "$source_config"
        echo "omo: Herdr config not found at $source_config" >&2
        return 1
    end
    command mkdir -p "$cache_root"
    command awk '
        BEGIN { in_ui = 0; seen_ui = 0 }
        /^\[ui\][[:space:]]*$/ {
            print "[ui]"
            print "sidebar_collapsed_mode = \"hidden\""
            print "sidebar_start_collapsed = true"
            in_ui = 1
            seen_ui = 1
            next
        }
        /^\[/ { in_ui = 0 }
        in_ui && /^[[:space:]]*sidebar_(collapsed_mode|start_collapsed)[[:space:]]*=/ { next }
        { print }
        END {
            if (!seen_ui) {
                print ""
                print "[ui]"
                print "sidebar_collapsed_mode = \"hidden\""
                print "sidebar_start_collapsed = true"
            }
        }
    ' "$source_config" >"$latte_config"
    or begin
        echo "omo: could not prepare the Latte Herdr config" >&2
        return 1
    end

    command open -na "$ghostty_app" --args \
        "--theme=$theme" \
        "--env=DOTFILES_CATPPUCCIN_FLAVOUR=latte" \
        "--env=HERDR_CONFIG_PATH=$latte_config" \
        "--initial-command=$herdr_command"
    or return 1

    # `open` returns before Ghostty and the Herdr server are ready.
    for attempt in (seq 1 150)
        if "$herdr_bin" --session $session pane list >/dev/null 2>&1
            set ready 1
            break
        end
        sleep 0.1
    end
    if test "$ready" -eq 0
        echo "omo: Herdr session '$session' did not start" >&2
        return 1
    end

    set -l created ("$herdr_bin" --session $session workspace create \
        --cwd "$cwd" \
        --label omo \
        --env DOTFILES_CATPPUCCIN_FLAVOUR=latte \
        --focus 2>/dev/null)
    set -l pane (printf '%s' "$created" | command jq -r '.result.root_pane.pane_id // empty')
    if test -z "$pane"
        echo "omo: could not create a Herdr workspace" >&2
        return 1
    end

    # A new pane starts its shell asynchronously. Sending the command before the
    # prompt appears can leave it unexecuted in the shell startup output.
    set ready 0
    for attempt in (seq 1 150)
        set -l output ("$herdr_bin" --session $session pane read "$pane" --lines 12 2>/dev/null)
        if string match -qr '❯|[#$%]' -- "$output"
            set ready 1
            break
        end
        sleep 0.1
    end
    if test "$ready" -eq 0
        echo "omo: pane '$pane' did not reach a shell prompt" >&2
        return 1
    end

    set -l words omo $argv
    set -l omo_command (string join ' ' -- (string escape -- $words))
    "$herdr_bin" --session $session pane run "$pane" "$omo_command"
end
