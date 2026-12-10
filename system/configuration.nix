{
  config,
  lib,
  pkgs,
  ...
}: {
  system.primaryUser = "liempo";

  # CLI tools (replaces brew install)
  environment.systemPackages = with pkgs; [
    pi-coding-agent
    tmux
    neovim
    ripgrep
  ];

  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
  ];

  # GUI apps and macOS VM tooling (declarative Homebrew)
  homebrew = {
    enable = true;
    onActivation.cleanup = "zap";
    taps = [
      {
        name = "abue-ammar/tinycast";
        trusted = true; # Homebrew 6+ HOMEBREW_REQUIRE_TAP_TRUST
      }
      {
        name = "ramazankara/tap";
        trusted = true; # Homebrew 6+ HOMEBREW_REQUIRE_TAP_TRUST
      }
    ];
    # Native macOS package includes the VM support needed by Podman Machine.
    brews = ["podman"];
    casks = [
      "crest-browser"
      "discord"
      "ghostty"
      "moonlight"
      "nightjar" # ramazankara/tap — Moonlight-protocol game-streaming client
      "opendisplay"
      "paseo"
      "stats"
      "tailscale-app"
      "android-studio"
      "tinycast" # abue-ammar/tinycast — macOS 26 Tahoe, arm64
      "virtualdj"
      "whatsapp"
      "zoom"
    ];
    # Xcode: manage manually in the App Store.
    # masApps detection relies on Spotlight indexing, which is disabled below.
    # Use macOS's built-in caffeinate CLI to prevent sleep.
  };

  # nix-darwin launchd labels: com.liempo.* (was org.nixos.*)
  launchd.labelPrefix = "com.liempo";

  # Boot daemon: /nix is not mounted yet, so the job can't exec a store path.
  # A named wrapper on the root volume waits for /nix, then execs the store
  # binary. Login Items shows the wrapper's basename instead of "sh".
  launchd.daemons.activate-system.serviceConfig.ProgramArguments = lib.mkForce [
    "/usr/local/libexec/com.liempo.activate-system"
  ];

  system.activationScripts.preActivation.text = ''
    install -d -m 755 /usr/local/libexec
    cat > /usr/local/libexec/com.liempo.activate-system << 'EOF'
    #!/bin/sh
    /bin/wait4path /nix/store || exit 1
    exec ${config.launchd.daemons.activate-system.command}
    EOF
    chmod 755 /usr/local/libexec/com.liempo.activate-system
  '';

  # Keep Spotlight indexing off; reload symbolic hotkeys after defaults write.
  # Also wrap Determinate's nix-hook if it still points to /bin/sh so System
  # Settings shows "determinate-nix-hook" instead of a generic "sh" (operator
  # preference: generic "sh" entries in Login Items are a mental health trigger).
  system.activationScripts.postActivation.text = ''
    echo "disabling Spotlight indexing" >&2
    /usr/bin/mdutil -a -i off >/dev/null 2>&1 || true

    nix_hook_plist="/Library/LaunchDaemons/systems.determinate.nix-installer.nix-hook.plist"
    nix_hook_bin="/usr/local/libexec/determinate-nix-hook"
    if [ -f "$nix_hook_plist" ]; then
      arg0=$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$nix_hook_plist" 2>/dev/null || true)
      arg1=$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:1' "$nix_hook_plist" 2>/dev/null || true)
      if [ "$arg0" = "/bin/sh" ] && [ "$arg1" = "-c" ]; then
        hook_cmd=$(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:2' "$nix_hook_plist")
        install -d -m 755 /usr/local/libexec
        printf '#!/bin/sh\n%s\n' "$hook_cmd" > "$nix_hook_bin"
        chmod 755 "$nix_hook_bin"
        /usr/libexec/PlistBuddy -c 'Delete :ProgramArguments' "$nix_hook_plist"
        /usr/libexec/PlistBuddy -c 'Add :ProgramArguments array' "$nix_hook_plist"
        /usr/libexec/PlistBuddy -c "Add :ProgramArguments:0 string $nix_hook_bin" "$nix_hook_plist"
        /bin/launchctl bootout system/systems.determinate.nix-installer.nix-hook >/dev/null 2>&1 || true
        /bin/launchctl bootstrap system "$nix_hook_plist" >/dev/null 2>&1 || true
      fi
    fi

    /usr/bin/sudo -u liempo /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u || true
  '';

  # macOS preferences: Stage Manager + native tiling (no third-party WM)
  system.defaults.WindowManager = {
    GloballyEnabled = true;
    AppWindowGroupingBehavior = true;
    AutoHide = false;

    EnableTilingByEdgeDrag = true;
    EnableTopTilingByEdgeDrag = true;
    EnableTilingOptionAccelerator = true;
    EnableTiledWindowMargins = true;
  };

  # Fast key repeat (macOS-wide, including Ghostty; units are 1/60 second).
  system.defaults.NSGlobalDomain = {
    InitialKeyRepeat = 15; # 250 ms before repeating
    KeyRepeat = 2; # ~33 ms between repeats
  };

  # ⌘Esc toggles Stage Manager (222); ⌘Space and ⌘` belong to Tinycast.
  system.defaults.CustomUserPreferences = {
    # Use key repeat instead of macOS's press-and-hold accent picker in Ghostty.
    "com.mitchellh.ghostty".ApplePressAndHoldEnabled = false;

    "com.apple.symbolichotkeys" = {
      AppleSymbolicHotKeys = {
        "27" = {
          enabled = false;
          value = {
            parameters = [
              96
              50
              1048576
            ];
            type = "standard";
          };
        };
        # Disable input-source shortcuts for this user on all keyboards.
        # Reserve Ctrl+Space for the tmux prefix.
        "60".enabled = false; # Previous input source (⌃Space)
        "61".enabled = false; # Next input source (⌃⌥Space)
        # Spotlight Search (⌘Space)
        "64".enabled = false;
        # Finder search window (⌘⌥Space)
        "65".enabled = false;
        "222" = {
          enabled = true;
          value = {
            parameters = [
              65535
              53
              1048576
            ];
            type = "standard";
          };
        };
      };
    };

    # Current Tinycast preferences. ⌘Space opens the palette; no app shortcut is bound.
    "com.tinycast.app" = {
      boundAppBundleIDs = [];
      boundCustomCommandIDs = [];
      boundQuicklinkIDs = [];
      calendarEnabled = true;
      clipboardRetentionDays = 1;
      compactMode = false;
      favoriteApps = [
        "com.mitchellh.ghostty"
        "company.thebrowser.Browser"
      ];
      hiddenLauncherItems = [
        "com.tinycast.app"
        "command:quit"
        "command:check-for-updates"
        "command:about"
        "command:import-from-raycast"
        "command:export-settings"
        "command:support"
        "command:import-settings"
        "command:search-emoji"
        "com.apple.Terminal"
      ];
      hiddenLauncherKinds = [];
      "hotkey.togglePalette" = "{\"combo\":{\"_0\":{\"carbonKeyCode\":49,\"carbonModifiers\":256}}}";
      launcherAliases = {
        "com.mitchellh.ghostty" = "Terminal";
        "command:settings" = "tinycast";
      };
      showInMenuBar = false;
      windowManagementEnabled = true;
      windowManagementGap = 16;
    };
  };

  # Determinate installer manages Nix itself
  nix.enable = false;

  system.stateVersion = 5;
  nixpkgs.hostPlatform = "aarch64-darwin";
}
