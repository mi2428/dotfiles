{ homeDirectory, userName, lib, hostName, ... }: {
  imports = [
    ../profiles/base.nix
    ../profiles/os/macos.nix
    ../modules/programs/herdr-app.nix
  ];

  home.username = userName;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "25.05";

  xdg.configFile."ghostty/config".text = lib.mkAfter "\nfont-size = 14\n";

  # Only the work Mac reaches the work bastions, so only it gets the
  # 1Password SSH agent. ~/.ssh/config includes this file at the top level.
  home.file = lib.mkIf (hostName == "macos-work") {
    ".ssh/config.d/1password.cf" = {
      force = true;
      text = ''
        Host *
          IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
      '';
    };
  };
}
