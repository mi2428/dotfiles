{ config, lib, pkgs, hostName, ... }:
let
  source = ../../files/config/omp;
  gatewayUrl = import ../../lib/sakura-gateway-url.nix { inherit hostName; };
  defaultProvider = if hostName == "macos-work" then "sakura-work" else "sakura";
  modelSource = builtins.readFile (source + /models.yml);
  workProviderPattern = "  sakura-work:\n    baseUrl: https://sakura-ai-engine-gateway.tailef845a.ts.net/v1";
  modelsConfig = lib.replaceStrings
    [ workProviderPattern ]
    [ "  sakura-work:\n    baseUrl: ${gatewayUrl}" ]
    modelSource;
  configParts = lib.splitString "enabledModels:\n" (builtins.readFile (source + /config.yml));
  defaultRole =
    if hostName == "macos-work"
    then "github-copilot/gpt-6-luna:high"
    else "${defaultProvider}/preview/DeepSeek-V4.1-Flash-1017";
  rolesConfig = lib.concatStringsSep "\n" (map
    (line:
      if hostName == "macos-work" && lib.hasPrefix "  default: " line
      then "  default: ${defaultRole}"
      else line)
    (lib.splitString "\n" (lib.replaceStrings
      [ "sakura/" ]
      [ "${defaultProvider}/" ]
      (builtins.head configParts))));
  defaultConfig = pkgs.writeText "omp-config.yml" (lib.concatStrings [
    rolesConfig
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
