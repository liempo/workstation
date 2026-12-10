{
  dots,
  lib,
  pkgs,
  ...
}: let
  dotconfig = "${dots}/home";
in {
  imports = [
    ./git.nix
    ./shell.nix
    ./packages.nix
    ./kvm.nix
  ];

  # Launchd user service; pair peers in the localhost GUI.
  services.syncthing = {
    enable = true;
    guiAddress = "127.0.0.1:8384";
    overrideDevices = false;
    overrideFolders = false;
    # Configure ~/Box (folder ID "box") in the GUI after pairing devstation.
    # Declaring the folder here would reset GUI-managed sharing on rebuild.
  };

  # Run syncthing directly (no /bin/sh wait4path wrapper) so macOS System Settings
  # labels it "syncthing" instead of "sh".
  launchd.agents.syncthing = {
    waitForNixStore = false;
    config = {
      Label = lib.mkForce "com.liempo.syncthing";
      ProgramArguments = lib.mkForce [
        "${pkgs.syncthing}/bin/syncthing"
        "serve"
        "--no-browser"
        "--no-restart"
        "--no-upgrade"
        "--gui-address=127.0.0.1:8384"
      ];
    };
  };

  # ---------------------------------------------------------------------------
  # Dotfiles / XDG config (ghostty, nvim, tmux, IdeaVim)
  # Leave wiring here. Shell, git, and packages live in their own modules.
  # ---------------------------------------------------------------------------

  home.file.".ideavimrc".source = "${dotconfig}/.ideavimrc";

  xdg.configFile = {
    "ghostty" = {
      source = "${dotconfig}/.config/ghostty";
      recursive = true;
    };
    "nvim" = {
      source = "${dotconfig}/.config/nvim";
    };
    "tmux" = {
      source = "${dotconfig}/.config/tmux";
      recursive = true;
    };
  };

  home.stateVersion = "24.11";
}
