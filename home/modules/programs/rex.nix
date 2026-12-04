{ lib, pkgs, ... }:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  rexTheme = ../../files/config/rex/themes/catppuccin-mocha.json;
  rexProvision = ../../files/libexec/dotfiles/rex-provision;
in
{
  xdg.configFile."rex/init.lua" = {
    force = true;
    source = ../../files/config/rex/init.lua;
  };

  # Rex keeps its appearance in macOS user defaults rather than a config file.
  # Provision it after linking so a fresh machine matches the Ghostty terminal.
  home.activation = lib.mkIf isDarwin {
    rexProvision = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      ${pkgs.python3}/bin/python3 ${rexProvision} ${rexTheme}
    '';
  };
}
