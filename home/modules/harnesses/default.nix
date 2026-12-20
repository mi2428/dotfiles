{ lib, ... }:
let
  dir = ./.;
  entries = builtins.readDir dir;
  modules = lib.filterAttrs (
    name: type: type == "regular" && name != "default.nix" && lib.hasSuffix ".nix" name
  ) entries;
in
{
  imports = map (name: dir + "/${name}") (builtins.attrNames modules);
}
