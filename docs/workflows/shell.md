# Shell

Shell config lives in `home/shell.nix`.
Home-manager enables Zsh with oh-my-zsh (afowler theme).
Afowler shows the short hostname, working directory, and repository status; the right prompt shows failed exit codes.
Integrations: fzf, zoxide, direnv. `EDITOR` and `VISUAL` default to `nvim`.
Zsh prepends `/opt/homebrew/bin` to `PATH` so Homebrew tools such as Podman are available.
Zsh exports `DOCKER_HOST` using the socket from `podman machine inspect podman-machine-default`.
The machine must exist for this lookup to succeed.
After changing this configuration, run `drs` and open a new shell.

SSH key auto-load at login lives in `home/git.nix` next to `gitAccounts`.
It is not in this module.

## Ghostty

`home/.config/ghostty/config` starts windows in `~`, disables window directory
inheritance, and disables macOS window-state restoration. Tabs and splits retain
their default directory inheritance. Apply with `drs`, then quit and reopen Ghostty.

`system/configuration.nix` disables Ghostty's press-and-hold accent picker and sets
macOS-wide key repeat: `InitialKeyRepeat = 15` (~250 ms delay), `KeyRepeat = 2`
(~33 ms between repeats). Lower values are faster. Apply with `drs`, then log out
and back in if the repeat settings do not take effect.

## Tmux

Zsh does not start or attach to tmux automatically. Run `tat [directory]` to attach
to or create a session for that directory (default: current directory), with new
sessions starting there. For example, `tat ~/.dots`. Inside tmux, it switches to
the matching session, creating it detached first if needed, without nesting tmux.
The calling shell's directory is unchanged.
Session names use the physical directory path, with the home prefix shortened to `~`
and dots/colons replaced by underscores (for example, `~/.dots` becomes `~/_dots`).
There is no hash suffix. Symlink paths share a session; paths differing only in
replaced characters can collide. Old hash-named sessions are not renamed.
There is no menu or shared `main` session; existing sessions are left untouched.
`TMUX_AUTO` and `TMUX_AUTO_MAIN` are no longer used.
`tat` runs tmux without replacing the shell, so detaching or exiting tmux returns to the shell.

Tmux uses built-in status formatting (no TPM/plugins); `PREFIX` appears while the prefix is active.
Inside tmux, press **Ctrl+Space** then **`f`** to open a `sesh` + `fzf --tmux` popup
(configured directly in `home/.config/tmux/tmux.conf`) with section labels (`Search`,
`Active Sessions`, `Preview`), Nerd Font icons, and live pane/directory previews
(`sesh preview`). By default it lists only active tmux sessions; as soon as you type,
it reloads `sesh` with `zoxide` results too. Use `Ctrl+t` (tmux), `Ctrl+z` (zoxide),
`Ctrl+a` (all), or `Ctrl+x` (kill session), or type an existing directory path and
press Enter to open a session there.

The tmux prefix is **Ctrl+Space**, followed by a command key (for example, `c`
creates a window). Ghostty sends it as CSI-u (`csi:32;5u`), rather than a NUL
byte through its `text` action. After changing Ghostty config, run `drs` and
reload Ghostty configuration with **Cmd+Shift+,**.

`system/configuration.nix` disables macOS input-source shortcuts (symbolic
hotkeys 60 and 61) so macOS does not intercept the prefix. These are per-user
preferences and apply to built-in and external keyboards; apply with `drs`.

Closing or detaching a terminal only drops the client. Sessions keep running until you kill the last pane, kill the tmux server, or reboot.

### SSH windows (no nested tmux)

| Keys after Ctrl+Space | Action |
|----------------------|--------|
| `%` | Side-by-side split; inherit this window's SSH host |
| `"` | Top/bottom split; inherit this window's SSH host |
| `c` | Standard new **local** window, even from an SSH window |

The former prefix + Shift+S popup binding is removed. To create an SSH window manually,
run `tmux-ssh-window new "$TMUX_PANE"` inside tmux.
Enter `devstation`, another SSH alias, or `user@host`; blank input or Ctrl+C cancels.
Put ports, keys, and jump hosts in `~/.ssh/config`, not the prompt.
Each SSH window records its destination in the window-local `@ssh-host` option;
its new splits open independent SSH shells on that host. Other windows are unaffected.
Local splits inherit the current pane's local directory. Remote splits start in the
remote login directory, not the current remote directory. Existing Ctrl+H/J/K/L
navigation, mouse support, H/L window switching, and theme remain unchanged.

This is opt-in: manually typing `ssh` in a local window does not mark it as remote.
Only the `%`/`"` bindings use inheritance; raw `tmux split-window` or other bindings
are not intercepted. There is no remote tmux and no helper to install on devstation.
Failed SSH panes remain visible (`remain-on-exit failed`); close with prefix `x`,
or retry with `:respawn-pane` from the tmux command prompt. Normal logout closes
the pane. SSH disconnection does not preserve remote processes as remote tmux would.

`home/scripts/tmux-ssh-window.sh` is packaged by Home Manager as `tmux-ssh-window`.
It uses tmux and OpenSSH only—no TPM, additional session manager, or SSH plugin.
After rebuilding, use a new tmux server or reload with
`tmux source-file ~/.config/tmux/tmux.conf` from the updated shell environment.
Validate the helper without real SSH connections or touching live sessions:

```sh
python3 tests/tmux-ssh-window.py  # requires Python 3, Bash, tmux
```

## Helpers

| Command | Alias | Purpose |
|---------|-------|---------|
| `drs` | none | Rebuild system config. Use `drs --impure` for writable symlinks. |
| `vact` | none | Activate or deactivate `./.venv` by directory. |
| `tat [directory]` | none | Attach to/create or switch to a directory's tmux session. |

### drs

`drs` means **darwin rebuild switch**.
See [rebuild.md](rebuild.md).

## System tools

Installed at system level (`system/configuration.nix`): tmux, neovim, zoxide, fzf, ripgrep, pi-coding-agent.

Installed via home-manager: git, gh, direnv, nodejs, bun, deno, fzf, zoxide.
Fzf and zoxide also have Zsh integrations.

## GUI apps

GUI apps are managed through Homebrew; see `homebrew.casks` in
`system/configuration.nix` for the current list.

Use macOS's built-in `caffeinate -i` to prevent idle sleep until Ctrl+C;
add `-d` to keep the display awake too.

Xcode is installed manually from the App Store (not managed by `drs`).
Use it for SourceKit in Neovim and native Apple builds.

Android SDK lives at `~/Library/Android/sdk` (Studio default). Home-manager sets `ANDROID_HOME` / `ANDROID_SDK_ROOT` and puts `platform-tools` on `PATH` for `adb`.
