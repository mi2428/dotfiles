{
  config,
  lib,
  ...
}:
let
  source = ../../files/config/herdr-app-latte;
  theme = ../../files/config/herdr-app/themes/catppuccin-latte.json;
  appHome = "${config.home.homeDirectory}/.config/herdr-app-latte";
in
{
  home.file = {
    ".local/bin/herdr-app-latte" = {
      source = ../../files/libexec/dotfiles/herdr-app-latte;
      force = true;
    };
    ".config/herdr-app-latte/themes/catppuccin-latte.json" = {
      source = theme;
      force = true;
    };
  };

  # Herdr rewrites settings.json and programs.json while it runs. Keep the
  # profile declarative by atomically replacing both from the dotfiles copy on
  # every activation instead of linking the app home into the Nix store.
  home.activation.installHerdrAppLatteConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    install -d -m 0700 "${appHome}" "${appHome}/themes"

    install_herdr_app_latte_file() {
      target=$1
      mode=$2
      src=$3
      tmp=$(mktemp "$target.XXXXXX")
      install -m "$mode" "$src" "$tmp"
      mv -f "$tmp" "$target"
    }

    install_herdr_app_latte_file "${appHome}/settings.json" 0600 ${source}/settings.json
    install_herdr_app_latte_file "${appHome}/programs.json" 0644 ${source}/programs.json
  '';
}
