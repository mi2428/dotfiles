{ config, lib, pkgs, hostName, ... }:
let
  source = ../../files/config/omp;
  gatewayUrl = import ../../lib/sakura-gateway-url.nix { inherit hostName; };
  workHost = import ../../lib/sakura-work-hosts.nix { inherit hostName; };
  defaultProvider = if workHost then "sakura-work" else "sakura";
  modelSource = builtins.readFile (source + /models.yml);
  workProviderPattern = "  sakura-work:\n    baseUrl: https://sakura-ai-engine-gateway.tailef845a.ts.net/v1";
  modelsConfig = lib.replaceStrings
    [ workProviderPattern ]
    [ "  sakura-work:\n    baseUrl: ${gatewayUrl}" ]
    modelSource;
  configParts = lib.splitString "enabledModels:\n" (builtins.readFile (source + /config.yml));
  defaultConfig = pkgs.writeText "omp-config.yml" (lib.concatStrings [
    (lib.replaceStrings [ "sakura/" ] [ "${defaultProvider}/" ] (builtins.head configParts))
    "enabledModels:\n"
    (lib.concatStrings (lib.drop 1 configParts))
  ]);
in
{
  home.file = {
    # Keep the standard URL fixed; only sakura-work follows the host gateway.
    ".omp/agent/models.yml".text = modelsConfig;
    ".omp/agent/AGENTS.md".source = source + /AGENTS.md;
    ".omp/agent/RULES.md".source = source + /RULES.md;
    ".omp/agent/extensions/dotfiles-bold-status.ts".source = source + /extensions/dotfiles-bold-status.ts;
    ".omp/agent/extensions/model-family-prompt.ts".source = source + /extensions/model-family-prompt.ts;
    ".omp/agent/prompts/model-family".source = source + /prompts/model-family;
    ".omp/agent/sakura-default.yml".source = source + /sakura-default.yml;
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
    install -m 0600 ${defaultConfig} "$config_tmp"
    mv -f "$config_tmp" "$agent_dir/config.yml"
    keybindings_tmp=$(mktemp "$agent_dir/keybindings.yml.XXXXXX")
    install -m 0600 ${source}/keybindings.yml "$keybindings_tmp"
    mv -f "$keybindings_tmp" "$agent_dir/keybindings.yml"
  '';
}
