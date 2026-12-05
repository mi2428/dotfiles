# macOS-only Latte launcher shared by omo, omp++, and oc++.
#
# `--light` is a launcher flag, not an agent flag. It adds a fresh workspace
# to the shared `latte-main` Herdr server and reuses an existing client window
# when one exists; a Ghostty window is opened only when no client is attached.
# Existing Herdr clients still share workspace focus, so duplicate clients
# should be closed by the user. `--light --isolated` creates an isolated
# `latte-<timestamp>-<pid>` server instead. Both use a config with the sidebar
# hidden from the first frame, and the Herdr server inherits
# DOTFILES_CATPPUCCIN_FLAVOUR=latte so panes created later stay light.
#
# This file is deployed only on Darwin through dotfiles.platform.fish.extraFiles.

function __dotfiles_launch_latte_from_argv
    set -l agent $argv[1]
    set -e argv[1]

    set -l isolated 0
    set -l agent_args

    for arg in $argv
        switch $arg
            case --light
            case --isolated
                set isolated 1
            case '*'
                set -a agent_args $arg
        end
    end

    if test "$isolated" -eq 1
        __dotfiles_launch_latte $agent --isolated $agent_args
    else
        __dotfiles_launch_latte $agent $agent_args
    end
end

function __dotfiles_launch_latte --description "Launch a Latte Ghostty + Herdr workspace and run an agent"
    set -l agent $argv[1]
    set -e argv[1]

    if test -z "$agent"
        echo "latte: missing agent command" >&2
        return 1
    end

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
    set -l label (string replace -a '++' '' $agent)
    if test -z "$label"
        set label $agent
    end

    if not test -d "$ghostty_app"
        set ghostty_app "$HOME/Applications/Ghostty.app"
    end
    if not test -d "$ghostty_app"
        echo "latte: Ghostty.app not found" >&2
        return 1
    end
    if not command -sq herdr
        echo "latte: herdr not found in PATH" >&2
        return 1
    end
    if not command -sq jq
        echo "latte: jq is required" >&2
        return 1
    end

    set -l herdr_bin (command -s herdr)
    if test -z "$herdr_bin"
        echo "latte: could not resolve the herdr executable" >&2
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
        echo "latte: Herdr config not found at $source_config" >&2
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
        echo "latte: could not prepare the Herdr config" >&2
        return 1
    end

    set -l need_window 1
    if test "$isolated" -eq 0
        if test "$HERDR_ENV" = 1; and test "$HERDR_SESSION" = "$session"
            set need_window 0
        else if "$herdr_bin" --session $session pane list >/dev/null 2>&1
            if command pgrep -f "ghostty.*--session $session" >/dev/null 2>&1
                set need_window 0
            end
        end
    end

    if test "$need_window" -eq 1
        command open -na "$ghostty_app" --args \
            "--theme=$theme" \
            "--env=DOTFILES_CATPPUCCIN_FLAVOUR=latte" \
            "--env=HERDR_CONFIG_PATH=$latte_config" \
            "--initial-command=$herdr_command"
        or return 1
    end

    # `open` returns before Ghostty and the Herdr server are ready.
    for attempt in (seq 1 150)
        if "$herdr_bin" --session $session pane list >/dev/null 2>&1
            set ready 1
            break
        end
        sleep 0.1
    end
    if test "$ready" -eq 0
        echo "latte: Herdr session '$session' did not start" >&2
        return 1
    end

    set -l created ("$herdr_bin" --session $session workspace create \
        --cwd "$cwd" \
        --label $label \
        --env DOTFILES_CATPPUCCIN_FLAVOUR=latte \
        --focus 2>/dev/null)
    set -l pane (printf '%s' "$created" | command jq -r '.result.root_pane.pane_id // empty')
    if test -z "$pane"
        echo "latte: could not create a Herdr workspace" >&2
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
        echo "latte: pane '$pane' did not reach a shell prompt" >&2
        return 1
    end

    set -l words $agent $argv
    set -l agent_command (string join ' ' -- (string escape -- $words))
    "$herdr_bin" --session $session pane run "$pane" "$agent_command"
end

if command -sq omo
    function omo --wraps omo --description "Run omo, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv omo $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        command omo $argv
    end
end

if command -sq omp
    function omp++ --wraps omp --description "Run omp with yolo approvals, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv omp++ $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        command omp --approval-mode yolo $argv
    end
end

if command -sq opencode
    function oc++ --wraps opencode --description "Run OpenCode with auto approvals, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv oc++ $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        __dotfiles_run_opencode opencode --auto $argv
    end
end

if command -sq oc-slim
    function oc-slim --wraps oc-slim --description "Run oc-slim, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv oc-slim $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        __dotfiles_run_opencode oc-slim $argv
    end

    function ocslim --wraps oc-slim --description "Run oc-slim, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv ocslim $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        __dotfiles_run_opencode oc-slim $argv
    end

    function ocslim++ --wraps oc-slim --description "Run oc-slim with auto approvals, or launch the Latte Ghostty/Herdr workspace with --light [--isolated]"
        if contains -- --light $argv
            __dotfiles_launch_latte_from_argv ocslim++ $argv
            return $status
        end
        if contains -- --isolated $argv
            echo "latte: --isolated requires --light" >&2
            return 2
        end
        __dotfiles_run_opencode oc-slim --auto $argv
    end
end
