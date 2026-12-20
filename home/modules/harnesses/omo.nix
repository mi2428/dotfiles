{ config, lib, pkgs, hostName, ... }:
let
  source = ../../files/config/omo;
  catalog = import ../../lib/agents-models.nix { inherit lib hostName; };

  omoCompat = {
    supportsStore = false;
    supportsDeveloperRole = false;
    supportsReasoningEffort = true;
    thinkingFormat = "openai";
    supportsUsageInStreaming = true;
    maxTokensField = "max_tokens";
    requiresReasoningContentOnAssistantMessages = false;
    supportsLongCacheRetention = false;
    sendSessionAffinityHeaders = false;
  };

  omoModel = provider: model: {
    inherit (model)
      id
      reasoning
      input
      contextWindow
      maxTokens
      ;
    name = if provider == "sakura-work" then model.workName else model.name;
    thinkingLevelMap = model.omo.thinkingLevelMap;
  };

  mkProvider = provider: {
    inherit (catalog.providers.${provider}) name baseUrl;
    api = "openai-completions";
    apiKey = "sakura";
    authHeader = false;
    compat = omoCompat;
    models = map (omoModel provider) (
      lib.filter (model: builtins.elem provider model.providers) (lib.attrValues catalog.models)
    );
  };

  modelsConfig = {
    "$schema" = "https://pi.dev/schemas/models.schema.json";
    providers = lib.mapAttrs (name: _: mkProvider name) catalog.availableProviders;
  };

  enabledModels = lib.concatMap (
    provider:
    lib.concatMap (
      key:
      let
        model = catalog.models.${key};
      in
      lib.optional (builtins.elem provider model.providers) (catalog.ref provider key)
    ) (builtins.attrNames catalog.models)
  ) (builtins.attrNames catalog.availableProviders);

  modelThinkingLevels = lib.listToAttrs (
    lib.concatMap (
      provider:
      lib.optional (builtins.elem provider catalog.models.deepseek.providers) {
        name = catalog.ref provider "deepseek";
        value = "high";
      }
    ) (builtins.attrNames catalog.availableProviders)
  );

  settingsConfig = {
    "$schema" = "https://pi.dev/schemas/settings.schema.json";
    theme = "catppuccin-latte/catppuccin-mocha";
    defaultProvider = catalog.defaultProvider;
    defaultModel = catalog.models.glm.id;
    defaultThinkingLevel = "max";
    inherit modelThinkingLevels enabledModels;
    compaction = {
      enabled = true;
      reserveTokens = 32768;
      keepRecentTokens = 20000;
    };
    retry.modelFallback = false;
  };

  displayName =
    if catalog.defaultProvider == "sakura-work" then
      "Sakura GLM-5.3 max (work)"
    else
      "Sakura GLM-5.3 max";

  omoConfig = pkgs.writeText "omo-omo.jsonc" (
    let
      rendered = lib.replaceStrings
        [ "__PROVIDER__" "__GLM__" "__DEEPSEEK__" "__DISPLAY_NAME__" ]
        [
          catalog.defaultProvider
          catalog.models.glm.id
          catalog.models.deepseek.id
          displayName
        ]
        (builtins.readFile (source + /omo.jsonc));
    in
    assert lib.assertMsg
      (!(lib.any (marker: lib.hasInfix marker rendered) [
        "__PROVIDER__"
        "__GLM__"
        "__DEEPSEEK__"
        "__DISPLAY_NAME__"
      ]))
      "unreplaced OmO template placeholder";
    rendered
  );

  modelsJson = pkgs.writeText "omo-models.json" (builtins.toJSON modelsConfig);
  settingsJson = pkgs.writeText "omo-settings.json" (builtins.toJSON settingsConfig);
in
{
  # mise owns the omo-ai package on both Omarchy and macOS.
  xdg.configFile."mise/conf.d/50-dotfiles-ai.toml".source =
    ../../files/config/mise/conf.d/50-dotfiles-ai.toml;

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
