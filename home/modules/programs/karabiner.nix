{ config, ... }: {
  # Karabiner-Elements writes karabiner.json whenever the configuration changes,
  # so a read-only symlink into the Nix store makes it fail with a permission
  # error. Point at the working-tree copy instead: the app can write it and the
  # repository file stays the source of truth.
  xdg.configFile."karabiner/karabiner.json" = {
    force = true;
    source = config.lib.file.mkOutOfStoreSymlink
      "${config.home.homeDirectory}/dotfiles/home/files/config/karabiner/karabiner.json";
  };
}
