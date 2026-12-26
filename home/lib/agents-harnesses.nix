# Harness registry: one loader for home/files/agents/harnesses/*.json.
#
# `ids` and `registry` are the single source for per-harness facts such as the
# skills root. Consumers must read the root from here instead of hardcoding a
# path, otherwise a change in the JSON silently diverges from the module that
# writes the app config.
{ lib }:
let
  dir = ../files/agents/harnesses;
  ids = map (lib.removeSuffix ".json") (
    lib.filter (lib.hasSuffix ".json") (builtins.attrNames (builtins.readDir dir))
  );
in
{
  inherit ids;
  registry = lib.genAttrs ids (
    id: builtins.fromJSON (builtins.readFile (dir + "/${id}.json"))
  );
}
