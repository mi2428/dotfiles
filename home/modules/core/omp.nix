{ config, lib, hostName, ... }:
let
  source = ../../files/config/omp;
  gatewayUrl = import ../../lib/sakura-gateway-url.nix { inherit hostName; };
in
{
  home.file = {
    ".omp/agent/models.yml".text = lib.replaceStrings
      [ "https://sakura-ai-engine-gateway.tailef845a.ts.net/v1" ]
      [ gatewayUrl ]
      (builtins.readFile (source + /models.yml));
    ".omp/agent/AGENTS.md".source = source + /AGENTS.md;
    ".omp/agent/RULES.md".source = source + /RULES.md;
    ".omp/agent/extensions/dotfiles-bold-status.ts".source = source + /extensions/dotfiles-bold-status.ts;
    ".omp/agent/themes/catppuccin-mocha-mauve.json".source =
      source + /themes/catppuccin-mocha-mauve.json;
    ".omp/agent/themes/catppuccin-latte-mauve.json".source =
      source + /themes/catppuccin-latte-mauve.json;
  };

  # OMP rewrites config.yml and migrates keybindings.yml. Keep them writable,
  # not store links. Declarative defaults replace interactive changes on each
  # activation.
  home.activation.installOmpConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    agent_dir="${config.home.homeDirectory}/.omp/agent"
    config_tmp=$(mktemp "$agent_dir/config.yml.XXXXXX")
    install -m 0600 ${source}/config.yml "$config_tmp"
    mv -f "$config_tmp" "$agent_dir/config.yml"
    keybindings_tmp=$(mktemp "$agent_dir/keybindings.yml.XXXXXX")
    install -m 0600 ${source}/keybindings.yml "$keybindings_tmp"
    mv -f "$keybindings_tmp" "$agent_dir/keybindings.yml"
  '';
}
