{config, pkgs, ...}: {
  # Android Studio default SDK; platform-tools provides `adb` after SDK setup.
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    ANDROID_HOME = "${config.home.homeDirectory}/Library/Android/sdk";
    ANDROID_SDK_ROOT = "${config.home.homeDirectory}/Library/Android/sdk";
  };
  home.sessionPath = [
    "${config.home.homeDirectory}/Library/Android/sdk/platform-tools"
  ];

  # Local tmux plugins (no TPM): tmux-sessions (CLI + plugin) and tmux-ssh (tmux-only plugin).
  home.packages = [
    pkgs.sesh
    (pkgs.writeShellApplication {
      name = "tmux-sessions";
      runtimeInputs = [ pkgs.sesh pkgs.tmux pkgs.fzf pkgs.zoxide pkgs.openssh pkgs.gawk pkgs.gnused pkgs.coreutils ];
      text = builtins.readFile ./.config/tmux/plugins/tmux-sessions/scripts/tmux-sessions.sh;
    })
  ];

  programs = {
    fzf = {
      enable = true;
      enableZshIntegration = true;
    };

    direnv = {
      enable = true;
      nix-direnv.enable = true;
      enableZshIntegration = true;
    };

    zoxide = {
      enable = true;
      enableZshIntegration = true;
    };

    zsh = {
      enable = true;
      oh-my-zsh = {
        enable = true;
        theme = "afowler";
        plugins = [
          "git"
        ];
      };
      initContent = ''
        # Make Homebrew tools (including Podman) available in interactive shells.
        export PATH="/opt/homebrew/bin:$PATH"

        # Route Docker API clients (e.g. Supabase) to the Podman VM.
        export DOCKER_HOST="unix://$(podman machine inspect podman-machine-default --format '{{.ConnectionInfo.PodmanSocket.Path}}')"

        tat() {
          if (( $# > 1 )); then
            print -u2 'Usage: tat [directory]'
            return 1
          fi
          sesh connect "''${1:-.}"
        }

        bindkey '^J' down-line-or-history
        bindkey '^K' up-line-or-history
        bindkey '^L' forward-char
        bindkey '^H' backward-char

        drs() {
          sudo darwin-rebuild switch --flake "$HOME/.dots#workstation" "$@"
        }
      '';
    };
  };
}
