{ lib, hostName }:
let
  gatewayUrl = import ./sakura-gateway-url.nix { inherit hostName; };
  workHost = import ./sakura-work-hosts.nix { inherit hostName; };
  defaultProvider = if workHost then "sakura-work" else "sakura";

  providers = {
    sakura = {
      name = "Sakura AI Engine";
      shortName = "Sakura";
      baseUrl = "https://sakura-ai-engine-gateway.tailef845a.ts.net/v1";
      available = true;
    };
    sakura-work = {
      name = "Sakura AI Engine Work";
      shortName = "Sakura Work";
      baseUrl = gatewayUrl;
      available = workHost;
    };
  };
  availableProviders = lib.filterAttrs (_: provider: provider.available) providers;

  modelsDir = ../files/agents/models;
  modelKeys = lib.filter (
    name: (builtins.readDir modelsDir).${name} == "directory"
  ) (builtins.attrNames (builtins.readDir modelsDir));
  models = lib.genAttrs modelKeys (
    key: builtins.fromJSON (builtins.readFile (modelsDir + "/${key}/model.json"))
  );

  sideModels = builtins.fromJSON (builtins.readFile ../files/agents/side-models.json);

  ref = provider: key: "${provider}/${models.${key}.id}";

  routes = (lib.listToAttrs (
    lib.concatMap (
      key:
      let
        model = models.${key};
      in
      map (provider: lib.nameValuePair (ref provider key) { model = key; }) (
        lib.filter (provider: builtins.elem provider model.providers) (
          builtins.attrNames availableProviders
        )
      )
    ) modelKeys
  )) // {
    "github-copilot/*" = null;
    "openai/*" = null;
  };
in
assert lib.all (key: builtins.pathExists (modelsDir + "/${key}/model.md")) modelKeys;
assert lib.all (key: builtins.pathExists (../files/agents/prompts/model + "/${key}.json")) modelKeys;
assert lib.all (
  key: lib.all (provider: builtins.hasAttr provider providers) models.${key}.providers
) modelKeys;
{
  inherit
    providers
    availableProviders
    models
    sideModels
    defaultProvider
    ref
    routes
    ;
}
