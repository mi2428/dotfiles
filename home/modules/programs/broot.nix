{ ... }: {
  programs.broot = {
    enable = true;
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableNushellIntegration = false;
    settings.imports = [
      "${../../files/config/broot/catppuccin-mocha-mauve.hjson}"
    ];
  };

  home.file.".config/broot/catppuccin-mocha-mauve.hjson".source =
    ../../files/config/broot/catppuccin-mocha-mauve.hjson;
  home.file.".config/broot/catppuccin-latte-mauve.hjson".source =
    ../../files/config/broot/catppuccin-latte-mauve.hjson;
}
