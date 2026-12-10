# Launchd labels (System Settings)

This guide covers how macOS names launchd jobs in System Settings.
Path: System Settings → General → Login Items → App Background Activity.

macOS picks a display name from:

1. `AssociatedBundleIdentifiers` mapped to an `.app` display name (when Launch Services resolves it).
2. Otherwise the basename of `ProgramArguments[0]` (so `/bin/sh` shows as `sh`).

## What this repo does

| Item | Label | Settings name |
|------|-------|---------------|
| SSH key auto-load (home-manager) | `com.liempo.ssh-add-keys` | `ssh-add-keys` |
| KVM monitor input switch (home-manager) | `com.liempo.kvm` | `kvm` |
| Syncthing (home-manager) | `com.liempo.syncthing` | `syncthing` |
| nix-darwin activate-system | `com.liempo.activate-system` | `com.liempo.activate-system` (`/usr/local/libexec` wrapper) |
| Determinate Nix daemon / store | `systems.determinate.*` | Determinate Systems (signed binaries) |
| Determinate nix-hook | `systems.determinate.nix-installer.nix-hook` | `determinate-nix-hook` (`/usr/local/libexec` wrapper) |

## Why jobs show as `sh`

Agents that start with `/bin/sh` show as `sh` in Settings (no stub `.app` / `AssociatedBundleIdentifiers`).

Early at boot, `/nix` may not be mounted yet, so boot jobs cannot exec a `/nix/store/...` path directly (that fails with `EX_CONFIG`).

The nix-darwin `activate-system` daemon uses a named wrapper instead:

```text
/usr/local/libexec/com.liempo.activate-system
  #!/bin/sh
  /bin/wait4path /nix/store || exit 1
  exec /nix/store/…-activate-system-start
```

The wrapper is written by `system.activationScripts.preActivation` in `system/configuration.nix`.
Its basename is the name Settings shows.

For the same reason — generic `sh` entries in Login Items are a mental health trigger for the operator — `postActivation` also wraps Determinate's `systems.determinate.nix-installer.nix-hook` plist into `/usr/local/libexec/determinate-nix-hook` whenever its `ProgramArguments` start with `/bin/sh -c`. It copies the exact command from Determinate's plist so updates to the hook command are preserved on the next `drs`.

## nix-darwin prefix

`system/configuration.nix` sets:

```nix
launchd.labelPrefix = "com.liempo";
```

The next `drs` replaces old `org.nixos.*` plists.

## Remove a stale agent

If an old agent remains after rebuild:

1. Unload the user agent if it still exists:
   `launchctl bootout gui/$(id -u)/org.nix-community.home.ssh-add-keys 2>/dev/null || true`
2. Unload the system daemon if it still exists:
   `sudo launchctl bootout system/org.nixos.activate-system 2>/dev/null || true`

## Inspect Settings names

Run these checks when System Settings shows an unexpected name:

```bash
sfltool dumpbtm | grep -A8 'Name: sh'
plutil -p /Library/LaunchDaemons/com.liempo.activate-system.plist
plutil -p /Library/LaunchDaemons/systems.determinate.nix-installer.nix-hook.plist
```

## Revert boot-daemon wrappers

To revert both boot daemons back to default `/bin/sh` execution:

1. Remove the `activate-system` wrapper (`launchd.daemons.activate-system` and `preActivation`) and the `determinate-nix-hook` block in `postActivation` from `system/configuration.nix`, then run `drs`.
2. Restore Determinate's `nix-hook` plist (or wait for the next Determinate update):

```bash
plist="/Library/LaunchDaemons/systems.determinate.nix-installer.nix-hook.plist"
sudo /usr/libexec/PlistBuddy -c 'Delete :ProgramArguments' "$plist"
sudo /usr/libexec/PlistBuddy -c 'Add :ProgramArguments array' "$plist"
sudo /usr/libexec/PlistBuddy -c 'Add :ProgramArguments:0 string /bin/sh' "$plist"
sudo /usr/libexec/PlistBuddy -c 'Add :ProgramArguments:1 string -c' "$plist"
sudo /usr/libexec/PlistBuddy -c 'Add :ProgramArguments:2 string "/bin/wait4path /nix/nix-installer && /nix/nix-installer repair"' "$plist"
sudo launchctl bootout system/systems.determinate.nix-installer.nix-hook 2>/dev/null || true
sudo launchctl bootstrap system "$plist"
```

3. Remove the wrapper scripts:

```bash
sudo rm -f /usr/local/libexec/com.liempo.activate-system /usr/local/libexec/determinate-nix-hook
```

## Limits

- Determinate owns `systems.determinate.nix-installer.nix-hook` and may overwrite its plist on Determinate updates; running `drs` re-applies the `/usr/local/libexec/determinate-nix-hook` wrapper automatically.
- nix-darwin `serviceConfig` has no freeform plist keys. System daemons cannot set `AssociatedBundleIdentifiers` without upstream changes.
- After you change executables, log out and log in (or reboot) if Settings still shows a stale name. BTM caches the old name.
- A leftover `~/Applications/Workstation.app` from older generations is unused; remove it by hand if it remains after `drs`.
