if not status is-interactive
    return
end

if not command -sq starship
    return
end

set -l starship_config_root "$HOME/.config"
if set -q XDG_CONFIG_HOME
    set starship_config_root "$XDG_CONFIG_HOME"
end

set -l starship_base "$starship_config_root/starship/starship.toml"
set -l starship_cache_root "$HOME/.cache/dotfiles"
if set -q XDG_CACHE_HOME
    set starship_cache_root "$XDG_CACHE_HOME/dotfiles"
end
set -l starship_source (path resolve "$starship_base")
set -l starship_key (string replace -a / _ -- (path dirname "$starship_source"))
set -l starship_config "$starship_cache_root/starship-$DOTFILES_CATPPUCCIN_FLAVOUR-$starship_key.toml"
if not test -f "$starship_config"; or test "$starship_source" -nt "$starship_config"
    command mkdir -p "$starship_cache_root"
    set -l starship_tmp "$starship_config.tmp.$fish_pid"
    if command sed -E "s/^palette = .*/palette = \"catppuccin_$DOTFILES_CATPPUCCIN_FLAVOUR\"/" "$starship_base" > "$starship_tmp"
        command mv "$starship_tmp" "$starship_config"
    else
        command rm -f "$starship_tmp"
        set starship_config "$starship_base"
    end
end
set -gx STARSHIP_CONFIG "$starship_config"

function starship_transient_prompt_func
    starship prompt $argv
end

function starship_transient_rprompt_func
end

starship init fish | source

# Fish 4.x has built-in transient prompts, but in this setup the built-in
# final-rendering path is not actually collapsing old prompts. Force the
# Starship repaint-based transient flow instead.
set -g fish_transient_prompt 0
bind --user \r __starship_transient_execute
bind --user -M insert \r __starship_transient_execute
