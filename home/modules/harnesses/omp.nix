{ config, lib, pkgs, hostName, ... }:
let
  source = ../../files/config/omp;
  catalog = import ../../lib/agents-models.nix { inherit lib hostName; };

  ompModel = provider: model: {
    inherit (model)
      id
      reasoning
      input
      contextWindow
      maxTokens
      ;
    name = if provider == "sakura-work" then model.workName else model.name;
    imageCountBudget = 3;
    compat = {
      supportsReasoningParams = model.omp.supportsReasoningParams;
      supportsSamplingParams = false;
      reasoningContentField = "reasoning";
      requiresReasoningContentForToolCalls = true;
      maxTokensField = "max_tokens";
      streamFirstEventTimeoutMs = 0;
      streamIdleTimeoutMs = 0;
    };
  } // lib.optionalAttrs model.omp.thinking {
    thinking = {
      mode = "effort";
      efforts = lib.filter (effort: effort != "none") model.efforts;
    };
  };

  modelList = provider: map (ompModel provider) (
    lib.filter (model: builtins.elem provider model.providers) (lib.attrValues catalog.models)
  );

  modelsYml = pkgs.writeText "omp-models.yml" (
    "# Generated from home/lib/agents-models.nix; edit the catalog, not this file.\n"
    + lib.generators.toYAML { } {
      providers = lib.mapAttrs (
        name: provider: {
          baseUrl = provider.baseUrl;
          api = "openai-completions";
          auth = "none";
          models = modelList name;
        }
      ) catalog.availableProviders;
    }
  );

  roles = [
    "default"
    "smol"
    "slow"
    "plan"
    "task"
    "tiny"
    "vision"
    "commit"
    "judge"
    "widget"
  ];

  enabledModels =
    lib.concatMap (
      provider:
      lib.concatMap (
        key:
        let
          model = catalog.models.${key};
        in
        lib.optional (builtins.elem provider model.providers) (catalog.ref provider key)
      ) (builtins.attrNames catalog.models)
    ) (builtins.attrNames catalog.availableProviders)
    ++ [ "github-copilot/*" ];

  routing = {
    modelRoles = lib.genAttrs roles (_: catalog.ref catalog.defaultProvider "deepseek");
    inherit enabledModels;
    modelProviderOrder = [ "github-copilot" ];
  };

  routingYaml = ''
    modelRoles:
    ${lib.concatStrings (
      map (role: "  ${role}: ${catalog.ref catalog.defaultProvider "deepseek"}\n") roles
    )}
    enabledModels:
    ${lib.concatStrings (map (model: "  - ${model}\n") routing.enabledModels)}
    modelProviderOrder:
    ${lib.concatStrings (map (provider: "  - ${provider}\n") routing.modelProviderOrder)}
  '';

  defaultConfig = pkgs.writeText "omp-config.yml" (
    "# Generated routing from home/lib/agents-models.nix; the settings below are source-controlled.\n"
    + routingYaml
    + builtins.readFile (source + /config.yml)
  );

  preset = pkgs.writeText "omp-sakura-default.yml" (
    "# One-shot all-role route to sakura; /switch only changes the active session model.\n"
    + lib.generators.toYAML { } {
      modelRoles = lib.genAttrs roles (_: catalog.ref "sakura" "deepseek");
      enabledModels = lib.concatMap (
        provider:
        lib.optional (builtins.elem provider catalog.models.deepseek.providers) (
          catalog.ref provider "deepseek"
        )
      ) (builtins.attrNames catalog.availableProviders);
    }
  );
in
{
  home.file = {
    ".omp/agent/models.yml".source = modelsYml;
    ".omp/agent/extensions/dotfiles-bold-status.ts".source = source + /extensions/dotfiles-bold-status.ts;
    ".omp/agent/extensions/model-discipline.ts".source = source + /extensions/model-discipline.ts;
    ".omp/agent/sakura-default.yml".source = preset;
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
