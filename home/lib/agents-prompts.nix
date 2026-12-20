{ lib, platformName }:
let
  root = ../files/agents;
  readText = path: builtins.readFile (root + "/${path}");
  readJson = path: builtins.fromJSON (readText path);
  platformKey = if platformName == "linux" || platformName == "omarchy" then "linux" else null;
  platformBlocks =
    if platformKey == null || !(builtins.pathExists (root + "/prompts/platform/${platformKey}.json")) then
      [ ]
    else
      (readJson "prompts/platform/${platformKey}.json").blocks;

  scopeBlocks =
    scope:
    if scope == "common" then
      (readJson "prompts/common.json").blocks
    else if scope == "platform" then
      platformBlocks
    else if lib.hasPrefix "harness:" scope then
      let
        target = lib.removePrefix "harness:" scope;
        parts = lib.splitString "/" target;
        harness = builtins.head parts;
        group = lib.last parts;
      in
      (readJson "prompts/harness/${harness}.json").groups.${group}
    else
      throw "unknown prompt scope: ${scope}";

  expand = includes: lib.concatMap scopeBlocks includes;

  lock = readJson "prompts.lock.json";
  lockKey = if platformKey == null then "default" else platformKey;

  listFiles =
    suffix: dir:
    lib.concatMap (
      name:
      let
        path = "${dir}/${name}";
        type = (builtins.readDir (root + "/${dir}")).${name};
      in
      if type == "directory" then
        listFiles suffix path
      else
        lib.optional (lib.hasSuffix suffix name) path
    ) (builtins.attrNames (builtins.readDir (root + "/${dir}")));
  promptFiles = listFiles ".md" "corpus" ++ listFiles ".md" "models";
  manifestFiles = listFiles ".json" "prompts";
  checkBlock =
    path:
    let
      expected =
        if builtins.hasAttr path lock.blocks then
          lock.blocks.${path}
        else
          throw "missing prompt block lock: ${path}";
    in
    builtins.hashString "sha256" (readText path) == expected;
  checkManifest =
    path:
    let
      expected =
        if builtins.hasAttr path lock.manifests then
          lock.manifests.${path}
        else
          throw "missing prompt manifest lock: ${path}";
    in
    builtins.hashString "sha256" (readText path) == expected;

  render =
    target:
    let
      manifest = readJson "prompts/targets/${target}.json";
      title = lib.removeSuffix "\n" (readText manifest.title);
      blocks = expand manifest.include;
      text = lib.concatStringsSep "\n\n" ([ title ] ++ map readText blocks);
      expected =
        if builtins.hasAttr target lock.${lockKey} then
          lock.${lockKey}.${target}
        else
          throw "missing prompt lock entry: ${lockKey}/${target}";
    in
    assert lib.assertMsg (builtins.hashString "sha256" text == expected)
      "prompt hash mismatch: ${lockKey}/${target}";
    text;
in
assert lib.all checkBlock promptFiles;
assert lib.all checkManifest manifestFiles;
{
  inherit render;
}
