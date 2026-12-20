{ config, lib, pkgs, hostName, ... }:
let
  source = ../../files/config/omo;
  gatewayUrl = import ../../lib/sakura-gateway-url.nix { inherit hostName; };
  workHost = import ../../lib/sakura-work-hosts.nix { inherit hostName; };
  defaultSakuraProvider = if workHost then "sakura-work" else "sakura";
  usesWorkProvider = defaultSakuraProvider == "sakura-work";
  modelsConfig = builtins.fromJSON (builtins.readFile (source + /models.json));
  sakuraWorkProvider = modelsConfig.providers.sakura // {
    name = "Sakura AI Engine Work";
    baseUrl = gatewayUrl;
    # The status line prints only the model name, so mark the work route there.
    models = map (model: model // { name = "${model.name} (work)"; })
      modelsConfig.providers.sakura.models;
  };
  modelsJson = pkgs.writeText "omo-models.json" (builtins.toJSON (modelsConfig // {
    providers = modelsConfig.providers // {
      "sakura-work" = sakuraWorkProvider;
    };
  }));
  settingsConfig = builtins.fromJSON (builtins.readFile (source + /settings.json));
  settingsJson = pkgs.writeText "omo-settings.json" (builtins.toJSON (settingsConfig // {
    defaultProvider = defaultSakuraProvider;
  }));
  omoConfig = pkgs.writeText "omo-omo.jsonc" (lib.replaceStrings
    ([ "sakura/" ]
      ++ lib.optional usesWorkProvider ''"display_name": "Sakura GLM-5.3 max"'')
    ([ "${defaultSakuraProvider}/" ]
      ++ lib.optional usesWorkProvider ''"display_name": "Sakura GLM-5.3 max (work)"'')
    (builtins.readFile (source + /omo.jsonc)));
in
{
  # mise owns the omo-ai package on both Omarchy and macOS.
  xdg.configFile."mise/conf.d/50-dotfiles-ai.toml".source =
    ../../files/config/mise/conf.d/50-dotfiles-ai.toml;

  home.file.".omo/agent/AGENTS.md".source = source + /AGENTS.md;
  home.file.".omo/agent/extensions/model-discipline.js".source =
    source + /extensions/model-discipline.js;
  home.file.".omo/agent/themes/catppuccin-mocha.json".source =
    source + /themes/catppuccin-mocha.json;
  home.file.".omo/agent/themes/catppuccin-latte.json".source =
    source + /themes/catppuccin-latte.json;

  # OmO rewrites settings.json and models.json (model discovery, /model), and
  # the migration engine can touch omo.jsonc. Keep them writable and atomically
  # replace the declared defaults on each activation, like OMP config.yml.
  home.activation.installOmoConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    omo_dir="${config.home.homeDirectory}/.omo"
    agent_dir="$omo_dir/agent"
    install -d -m 0700 "$omo_dir" "$agent_dir"

    install_omo_file() {
      target=$1
      mode=$2
      src=$3
      tmp=$(mktemp "$target.XXXXXX")
      install -m "$mode" "$src" "$tmp"
      mv -f "$tmp" "$target"
    }

    install_omo_file "$omo_dir/omo.jsonc" 0600 ${omoConfig}
    install_omo_file "$agent_dir/models.json" 0600 ${modelsJson}
    install_omo_file "$agent_dir/settings.json" 0600 ${settingsJson}
  '';
}
