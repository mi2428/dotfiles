{
  config,
  lib,
  pkgs,
  userName,
  homeDirectory,
  ...
}:
let
  androidHost = import pkgs.path { system = "x86_64-linux"; };
  herdrAppInstaller = pkgs.fetchurl {
    url = "https://releases.herdr.dev/app/install.sh";
    hash = "sha256-tjbWbPVOtC4W5H+yvkGan/Le0NwezD20b7LMGT3aksI=";
  };
in
{
  imports = [
    ../profiles/base.nix
    ../profiles/os/linux.nix
  ];

  # Reuse the macOS shell stack while retaining Omarchy's session bootstrap.
  # First activation: HOME_MANAGER_BACKUP_EXT=before-dotfiles ./bootstrap/bootstrap.sh
  # Register another machine in host-map.sh and adjust its display/device profile first.
  home.username = userName;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "25.05";
  xdg.configFile."ghostty/config".text = lib.mkAfter "\nfont-size = 11\n";
  # Activation integrations use OS-managed Herdr and AI tools from the caller's PATH.
  home.emptyActivationPath = false;
  # Secret archives may contain a macOS-only pinentry path.
  home.file.".gnupg/gpg-agent.conf" = {
    force = true;
    text = "pinentry-program /usr/bin/pinentry-gnome3\n";
  };
  # Install Brewfile counterparts with task pacman.sync before switching profiles.
  # Omarchy's existing mise policy is not changed by the package installation.
  # Ghostty, Herdr, and tmux honor SHELL. Changing passwd's login shell needs chsh.
  home.sessionVariables.SHELL = "${config.home.profileDirectory}/bin/fish";
  # Keep keybindings in dotfiles while leaving other Omarchy preferences writable.
  xdg.configFile."hypr/bindings.lua" = {
    source = ../files/config/hypr/omarchy/bindings.lua;
    force = true;
  };
  # This machine's display layout; other hosts have different monitors.
  xdg.configFile."hypr/monitors.lua" = {
    source = ../files/config/hypr/omarchy/monitors.lua;
    force = true;
  };
  # The US semicolon key is swapped with colon through a keymap, built below
  # from this custom layout into input:kb_file.
  xdg.configFile."hypr/input.lua" = {
    source = ../files/config/hypr/omarchy/input.lua;
    force = true;
  };
  xdg.configFile."xkb/symbols/usquote".source = ../files/xkb/symbols/usquote;
  xdg.configFile."walker/config.toml".source = ../files/config/walker/config.toml;
  xdg.configFile."walker/themes/catppuccin-mocha/style.css".source =
    ../files/config/walker/themes/catppuccin-mocha/style.css;
  xdg.configFile."elephant/runner.toml".source = ../files/config/elephant/runner.toml;
  # Source through the project's local .envrc, not the global shell environment.
  # Store references keep QEMU's guest libraries alive across Nix garbage collection.
  xdg.dataFile."dropcheck-agent/env.sh".text = ''
    export JAVA_HOME=/usr/lib/jvm/java-17-openjdk
    export ANDROID_HOME="$HOME/Android/Sdk"
    export ANDROID_USER_HOME="$HOME/.android"
    export GOTOOLCHAIN=go1.26.8
    export GOFLAGS=-p=1
    export PATH="$HOME/.local/share/dropcheck-agent/bin:$HOME/io/dropcheck-agent/controller/dist:$PATH"
    export QEMU_LD_PREFIX=${androidHost.glibc.out}
    export QEMU_SET_ENV=LD_LIBRARY_PATH=${androidHost.glibc.out}/lib:${androidHost.stdenv.cc.cc.lib}/lib:${androidHost.zlib}/lib
  '';
  programs.bash = {
    enable = true;
    # Omarchy needs its environment even in non-interactive SSH shells.
    bashrcExtra = ''
      source /usr/share/omarchy/default/bash/env-bootstrap
      source "$HOME/.nix-profile/etc/profile.d/nix.sh"
    '';
    initExtra = ''
      source "$OMARCHY_PATH/default/bash/rc"
    '';
  };
  # Fish does not read Omarchy's POSIX shell bootstrap from /etc/profile.d.
  xdg.configFile."fish/conf.d/02_omarchy.fish".text = ''
    set -gx OMARCHY_PATH (bash -c '. /usr/share/omarchy/default/bash/env-bootstrap; printf %s "$OMARCHY_PATH"')
  '';
  home.activation.checkOmarchyIdentity = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    source ${../../bootstrap/host-map.sh}
    if [ "$(map_linux_machine_id_to_host "$(cat /etc/machine-id)")" != omarchy ]; then
      echo 'Refusing to apply Omarchy overrides to an unregistered machine.' >&2
      exit 1
    fi
    test -f /usr/share/omarchy/default/hypr/bootstrap.lua
  '';
  # input:kb_file needs a compiled keymap, and xkbcommon resolves usquote from
  # the linked symbols directory. Regenerate it whenever the layout changes.
  home.activation.compileUsQuoteKeymap = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if command -v xkbcli >/dev/null 2>&1; then
      keymap_dir="${config.home.homeDirectory}/.local/share/dotfiles"
      mkdir -p "$keymap_dir"
      XKB_CONFIG_EXTRA_PATH="${config.home.homeDirectory}/.config/xkb" \
        xkbcli compile-keymap --layout usquote --options ctrl:nocaps \
          > "$keymap_dir/usquote.xkb.tmp"
      mv -f "$keymap_dir/usquote.xkb.tmp" "$keymap_dir/usquote.xkb"
    else
      echo 'xkbcli not found; leaving the usquote keymap unchanged' >&2
    fi
  '';

  home.activation.installHerdrApp = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    if [ ! -x "$HOME/.local/bin/herdr-app" ]; then
      HERDR_RELEASES_URL=https://releases.herdr.dev sh ${herdrAppInstaller}
    fi
    test -x "$HOME/.local/bin/hc" || {
      echo 'Herdr app needs herdr-core (hc)' >&2
      exit 1
    }
  '';
  # Herdr rewrites settings.json while it runs. Keep the terminal font
  # declarative by atomically replacing the file from dotfiles on every
  # activation instead of linking the app home into the Nix store.
  home.activation.installHerdrAppSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    herdr_app_home="$HOME/.config/herdr-app"
    install -d -m 0700 "$herdr_app_home"
    tmp=$(mktemp "$herdr_app_home/settings.json.XXXXXX")
    install -m 0600 ${../files/config/herdr-app/settings.json} "$tmp"
    mv -f "$tmp" "$herdr_app_home/settings.json"
  '';
  # Walker, Elephant, and Loupe are pacman-owned; run task pacman.sync before
  # switching profiles. Walker needs Elephant's GApplication service.
  systemd.user.services.elephant = {
    Unit = {
      Description = "Elephant data provider";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "/usr/bin/elephant";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
  systemd.user.services.walker = {
    Unit = {
      Description = "Walker launcher service";
      After = [ "graphical-session.target" "elephant.service" ];
      PartOf = [ "graphical-session.target" ];
      Requires = [ "elephant.service" ];
    };
    Service = {
      ExecStart = "/usr/bin/walker --gapplication-service";
      Restart = "on-failure";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  systemd.user.services.omarchy-awake-reset-idle = {
    Unit.Description = "Restore Omarchy idle after awake mode ends on reboot";
    Service = {
      Type = "oneshot";
      ExecStart = "${homeDirectory}/.local/bin/omarchy-toggle-awake --reconcile";
    };
    Install.WantedBy = [ "default.target" ];
  };
  # Other desktop preferences remain writable files owned by Omarchy.
  xdg.configFile."uwsm/env.d/90-dotfiles-nix".text = ''
    . "$HOME/.nix-profile/etc/profile.d/nix.sh"
    . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
  '';
}
