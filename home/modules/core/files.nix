{
  config,
  lib,
  pkgs,
  platformName,
  ...
}:
let
  mkLink = source: {
    force = true;
    inherit source;
  };
  catppuccinYazi = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "yazi";
    rev = "baaf5d1c9427b836fbefd126aa855f9eab7a9d0d";
    hash = "sha256-L6SApM07CSQk0znEsFP8WaxW+ZHcindXo612r1XcwIg=";
  };
  catppuccinBat = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "bat";
    rev = "6810349b28055dce54076712fc05fc68da4b8ec0";
    hash = "sha256-lJapSgRVENTrbmpVyn+UQabC9fpV1G1e+CdlJ090uvg=";
  };
  catppuccinFcitx5 = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "fcitx5";
    rev = "393845cf3ed0e0000bfe57fe1b9ad75748e2547f";
    hash = "sha256-ss0kW+ulvMhxeZKBrjQ7E5Cya+02eJrGsE4OLEkqKks=";
  };
  # Fcitx5 has no line-height option: each candidate row is the font height plus
  # InputPanel/TextMargin top/bottom. Shrink those, and the matching highlight
  # margins, to tighten vertical spacing.
  fcitx5ThemeConf = pkgs.writeText "fcitx5-catppuccin-mocha-mauve-theme.conf" (
    lib.replaceStrings
      [ "Top=8" "Bottom=8" ]
      [ "Top=3" "Bottom=3" ]
      (builtins.readFile "${catppuccinFcitx5}/src/catppuccin-mocha-mauve/theme.conf")
  );
  fcitx5Theme = pkgs.runCommandLocal "fcitx5-catppuccin-mocha-mauve" { } ''
    mkdir -p $out
    for file in arrow.png highlight.svg panel.svg radio.png; do
      ln -s ${catppuccinFcitx5}/src/catppuccin-mocha-mauve/$file $out/$file
    done
    ln -s ${fcitx5ThemeConf} $out/theme.conf
  '';
  yaziConfig = pkgs.runCommandLocal "dotfiles-yazi-config" { } ''
    mkdir -p "$out"
    ln -s "${../../files/config/yazi/theme.toml}" "$out/theme.toml"
    ln -s "${catppuccinBat}/themes/Catppuccin Mocha.tmTheme" "$out/Catppuccin-mocha.tmTheme"
    ln -s "${../../files/config/yazi/keymap.toml}" "$out/keymap.toml"
    ln -s "${../../files/config/yazi/init.lua}" "$out/init.lua"
    mkdir -p "$out/plugins"
    ln -s "${../../files/config/yazi/plugins/enter-cd-or-open.yazi}" "$out/plugins/enter-cd-or-open.yazi"
  '';
  binRoot = ../../../bin;
  binFiles = lib.mapAttrs' (
    name: _: lib.nameValuePair ".local/bin/${name}" (mkLink (binRoot + "/${name}"))
  ) (lib.filterAttrs (_: type: type == "regular") (builtins.readDir binRoot));
  codexNvimEditEvent = ../../files/libexec/dotfiles/codex-nvim-edit-event;
  ghReviewPreview = ../../files/libexec/dotfiles/gh-review-preview;
  hermesConfig = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/home/files/hermes/config.yaml";
  macCompatibilityFiles = lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    "Library/Application Support/com.mitchellh.ghostty/config" =
      mkLink ../../files/config/ghostty/config.macos;
    "Library/Application Support/com.mitchellh.ghostty/themes" =
      mkLink ../../files/config/ghostty/themes;
    "Library/Application Support/lazygit/config.yml" = mkLink ../../files/config/lazygit/config.yml;
    "Library/Application Support/lazygit/functions.sh" = mkLink ../../files/config/lazygit/functions.sh;
    "Library/Application Support/lazygit/themes-mergable" =
      mkLink ../../files/config/lazygit/themes-mergable;
    "Library/Application Support/jesseduffield/lazydocker/config.yml" =
      mkLink ../../files/config/lazydocker/config.yml;
    "Library/Application Support/k9s/config.yaml" = mkLink ../../files/config/k9s/config.yaml;
    "Library/Application Support/k9s/skins" = mkLink ../../files/config/k9s/skins;
  };
in
{
  xdg.configFile = {
    "atuin/config.toml" = mkLink ../../files/config/atuin/config.toml;
    "bat" = mkLink ../../files/config/bat;
    "btop" = mkLink ../../files/config/btop;
    "e1s/config.yml" = mkLink ../../files/config/e1s/config.yml;
    "e1s/config-latte.yml" = mkLink ../../files/config/e1s/config-latte.yml;
    "e1s/config-frappe.yml" = mkLink ../../files/config/e1s/config-frappe.yml;
    "e1s/config-macchiato.yml" = mkLink ../../files/config/e1s/config-macchiato.yml;
    "eza" = mkLink ../../files/config/eza;
    # Fcitx5 rewrites classicui.conf in place, so keep the link writable.
    "fcitx5/conf/classicui.conf" = {
      force = true;
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/home/files/config/fcitx5/conf/classicui.conf";
    };
    "fzf" = mkLink ../../files/config/fzf;
    "ghostty/config" = {
      force = true;
      text = builtins.readFile ../../files/config/ghostty/config.ghostty;
    };
    "ghostty/themes" = mkLink ../../files/config/ghostty/themes;
    "ghostty/shaders" = mkLink ../../files/config/ghostty/shaders;
    "glow" = mkLink ../../files/config/glow;
    "gh-dash/config.yml" = mkLink ../../files/config/gh-dash/config.yml;
    "herdr/config.toml" = mkLink ../../files/config/herdr/config.toml;
    "herdr/lazygit-unified.yml" = mkLink ../../files/config/herdr/lazygit-unified.yml;
    "hunk" = mkLink ../../files/config/hunk;
    "k9s" = mkLink ../../files/config/k9s;
    "lazydocker/config.yml" = mkLink ../../files/config/lazydocker/config.yml;
    "lazygit" = mkLink ../../files/config/lazygit;
    "leaf" = mkLink ../../files/config/leaf;
    "starship" = mkLink ../../files/config/starship;
    "tuicr/config.toml" = mkLink ../../files/config/tuicr/config.toml;
    "yazi" = mkLink yaziConfig;
  };

  # Fcitx5 loads themes from the XDG data directories, not the config ones.
  xdg.dataFile = {
    "fcitx5/themes/catppuccin-mocha-mauve" = mkLink fcitx5Theme;
  };

  home = {
    file =
      binFiles
      // macCompatibilityFiles
      // {
        ".local/scripts/dotfiles-dev.sh" = mkLink ../../../scripts/dotfiles-dev.sh;
        ".local/scripts/opencode-profile.sh" = mkLink ../../../scripts/opencode-profile.sh;
        ".codex/dot-q.config.toml" = mkLink ../../files/codex-dot-q.config.toml;
        ".codex/en.config.toml" = mkLink ../../files/codex-en.config.toml;
        ".local/libexec/dotfiles/codex-nvim-edit-event" = mkLink codexNvimEditEvent;
        ".local/libexec/dotfiles/gh-review-preview" = mkLink ghReviewPreview;
        ".gitignore" = mkLink ../../files/git/gitignore;
        ".curlrc" = mkLink ../../files/curl/curlrc;
        ".lesskey" = mkLink ../../files/less/lesskey;
        ".screenrc" = mkLink ../../files/screen/screenrc;
        ".wgetrc" = mkLink ../../files/wget/wgetrc;
        ".hermes/config.yaml" = mkLink hermesConfig;
      };

    activation = {
      installHerdrAgentIntegrations = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        export PATH="${lib.concatStringsSep ":" config.home.sessionPath}:$PATH"
        herdr_bin=$(command -v herdr || true)
        if [ -z "$herdr_bin" ]; then
          if [ "${platformName}" = docker ]; then
            exit 0
          fi
          echo 'Herdr is missing from PATH' >&2
          exit 1
        fi

        for target in claude codex omp; do
          if command -v "$target" >/dev/null 2>&1; then
            "$herdr_bin" integration install "$target" >/dev/null
          fi
        done
        # The managed OpenCode profiles need these plugin files on first activation.
        # Herdr updates cli.json atomically; never let it follow a Nix store link.
        opencode_cli="${config.home.homeDirectory}/.config/opencode/cli.json"
        if [ -L "$opencode_cli" ]; then
          cli_copy=$(mktemp "$opencode_cli.XXXXXX")
          install -m 0644 "$opencode_cli" "$cli_copy"
          mv "$cli_copy" "$opencode_cli"
        fi
        "$herdr_bin" integration install opencode >/dev/null
      '';

      # Herdr owns its SessionStart hook but preserves other entries in
      # ~/.codex/hooks.json. Merge the private Neovim edit bridge from its
      # immutable source; linkGeneration then projects the matching libexec path.
      installCodexNvimEditHooks = lib.hm.dag.entryAfter [ "installHerdrAgentIntegrations" ] ''
        if [ -d "${config.home.homeDirectory}/.codex" ]; then
          ${pkgs.python3}/bin/python3 \
            "${codexNvimEditEvent}" \
            install --quiet
        fi
      '';
    };
  };
}
