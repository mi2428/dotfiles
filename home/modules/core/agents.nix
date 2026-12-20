{ config, lib, pkgs, hostName, platformName, ... }:
let
  mkLink = source: {
    force = true;
    inherit source;
  };

  catalog = import ../../lib/agents-models.nix { inherit lib hostName; };
  prompts = import ../../lib/agents-prompts.nix { inherit lib platformName; };

  agentsDir = ../../files/agents;
  harnessDir = agentsDir + /harnesses;
  harnessIds = map (name: lib.removeSuffix ".json" name) (
    lib.filter (name: lib.hasSuffix ".json" name) (builtins.attrNames (builtins.readDir harnessDir))
  );
  harnessRegistry = lib.genAttrs harnessIds (
    id: builtins.fromJSON (builtins.readFile (harnessDir + "/${id}.json"))
  );

  skillsManifest = builtins.fromJSON (builtins.readFile (agentsDir + /skills.manifest.json));
  herdrAgentLayout = pkgs.fetchFromGitHub {
    owner = "mi2428";
    repo = "herdr-agent-layout";
    rev = "8498296a84323f53b31229a3bdb3410ce1ba5cdf";
    hash = "sha256-hSCwYyWEYlurYNn4O0v7XUE5SpuMyEca62aTg5iRBXY=";
  };
  skillSources = {
    ascii-explain = agentsDir + /skills/ascii-explain;
    herdr-agent-layout = "${herdrAgentLayout}/skills/herdr-agent-layout";
    obsidian-export = agentsDir + /skills/obsidian-export;
    omo-watch = agentsDir + /skills/omo-watch;
    pr-review = agentsDir + /skills/pr-review;
    repo-qa = agentsDir + /skills/repo-qa;
    showme = agentsDir + /skills/showme;
    terminal-pane = agentsDir + /skills/terminal-pane;
    xref-trace = agentsDir + /skills/xref-trace;
  };

  staticFiles = lib.listToAttrs (
    lib.concatMap (
      id:
      map
        (entry: lib.nameValuePair entry.path { text = prompts.render entry.target; })
        harnessRegistry.${id}.static
    ) harnessIds
  );

  skillRoots = lib.unique (
    lib.filter (root: root != null) (
      map (harness: harness.skills.root or null) (lib.attrValues harnessRegistry)
    )
  );
  rootHarnesses = root: lib.filter (
    id: (harnessRegistry.${id}.skills.root or null) == root
  ) harnessIds;
  skillsForRoot = root: lib.filter (
    name:
    lib.any (id: builtins.elem id skillsManifest.skills.${name}.harnesses) (rootHarnesses root)
  ) (builtins.attrNames skillsManifest.skills);
  skillFiles = lib.listToAttrs (
    lib.concatMap (
      root:
      map (name: lib.nameValuePair "${root}/${name}" (mkLink skillSources.${name})) (
        skillsForRoot root
      )
    ) skillRoots
  );

  modelRows = lib.removeSuffix "\n" (
    lib.concatStrings (
      lib.mapAttrsToList (
        key: model: "| `${key}` | `${model.id}` | ${lib.concatStringsSep ", " (map (provider: "`${provider}`") model.providers)} | `models/${key}/model.md` |\n"
      ) catalog.models
    )
  );
  sideModelRows = lib.removeSuffix "\n" (
    lib.concatStrings (
      lib.mapAttrsToList (
        provider: models: "| `${provider}` | ${lib.concatStringsSep ", " (map (id: "`${id}`") (builtins.attrNames models))} |\n"
      ) catalog.sideModels
    )
  );
  harnessRows = lib.removeSuffix "\n" (
    lib.concatStrings (
      lib.mapAttrsToList (
        id: harness:
        let
          static = lib.concatStringsSep ", " (
            map (entry: "`${entry.target}` → `${entry.path}`") harness.static
          );
          runtime =
            if harness.runtime == null then
              "none"
            else
              "`${harness.runtime.driver}` / ${harness.runtime.placement}";
          skills = if harness.skills.root == null then "none" else "`${harness.skills.root}`";
          config = if harness.config == null then "none" else "`${harness.config}`";
        in
        "| `${id}` | ${if static == "" then "none" else static} | ${runtime} | ${skills} | ${config} |\n"
      ) harnessRegistry
    )
  );

  promptLock = builtins.fromJSON (builtins.readFile (agentsDir + /prompts.lock.json));
  chatPrompt = builtins.readFile ../../files/config/opencode/agents/chat.md;

  readmeTemplate = builtins.readFile (agentsDir + /README.md.in);
  readme = lib.replaceStrings
    [ "<!-- MODEL_ROWS -->" "<!-- SIDE_MODEL_ROWS -->" "<!-- HARNESS_ROWS -->" ]
    [ modelRows sideModelRows harnessRows ]
    readmeTemplate;

  sharedFiles = {
    ".agents/corpus" = {
      force = true;
      source = agentsDir + /corpus;
    };
    ".agents/prompts" = {
      force = true;
      source = agentsDir + /prompts;
    };
    ".agents/models" = {
      force = true;
      source = agentsDir + /models;
    };
    ".agents/harnesses" = {
      force = true;
      source = agentsDir + /harnesses;
    };
    ".agents/lib.js".source = agentsDir + /lib.js;
    ".agents/routes.json".text = builtins.toJSON catalog.routes;
    ".agents/README.md".text = readme;
    ".agents/skills.manifest.json".source = agentsDir + /skills.manifest.json;
    ".agents/prompts.lock.json".source = agentsDir + /prompts.lock.json;
    ".agents/commands/showme.md" = mkLink ../../files/config/opencode/commands/showme.md;
    ".local/bin/pane" = mkLink (agentsDir + /skills/terminal-pane/pane.py);
    ".local/bin/hc" = mkLink (agentsDir + /skills/omo-watch/bin/hc);
  };
in
assert lib.all (name: builtins.hasAttr name skillSources) (
  builtins.attrNames skillsManifest.skills
);
assert builtins.hashString "sha256" chatPrompt == promptLock.chat;
assert lib.all (
  id: harnessRegistry.${id}.config == null
    || builtins.pathExists (../harnesses + "/${harnessRegistry.${id}.config}.nix")
) harnessIds;
assert lib.all (
  name: lib.all (id: builtins.hasAttr id harnessRegistry) skillsManifest.skills.${name}.harnesses
) (builtins.attrNames skillsManifest.skills);
assert lib.all (marker: lib.hasInfix marker readmeTemplate) [
  "<!-- MODEL_ROWS -->"
  "<!-- SIDE_MODEL_ROWS -->"
  "<!-- HARNESS_ROWS -->"
];
{
  home.activation.cleanLegacyAgents = lib.hm.dag.entryBefore [ "linkGeneration" ] ''
    legacy_ai="${config.home.homeDirectory}/.config/ai"
    if [ -L "$legacy_ai/discipline" ]; then
      rm -f "$legacy_ai/discipline"
    fi
    if [ -d "$legacy_ai" ] && [ -z "$(ls -A "$legacy_ai" 2>/dev/null)" ]; then
      rmdir "$legacy_ai"
    fi
    legacy_instructions="${config.home.homeDirectory}/.agents/instructions"
    if [ -L "$legacy_instructions" ]; then
      rm -f "$legacy_instructions"
    fi
  '';

  home.file = sharedFiles // staticFiles // skillFiles;
}
