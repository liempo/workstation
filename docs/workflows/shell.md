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

Tmux uses built-in status formatting and two local, TPM-compatible plugins loaded
directly from `home/.config/tmux/plugins/` (no TPM): `tmux-sessions` and `tmux-ssh`.
`tmux-sessions` is also packaged on `PATH` by `home/shell.nix`.

The tmux prefix is **Ctrl+Space**, followed by a command key (for example, `c`
creates a window). Ghostty sends it as CSI-u (`csi:32;5u`), rather than a NUL
byte through its `text` action. After changing Ghostty config, run `drs` and
reload Ghostty configuration with **Cmd+Shift+,**.

`system/configuration.nix` disables macOS input-source shortcuts (symbolic
hotkeys 60 and 61) so macOS does not intercept the prefix. These are per-user
preferences and apply to built-in and external keyboards; apply with `drs`.

Closing or detaching a terminal only drops the client. Sessions keep running until you kill the last pane, kill the tmux server, or reboot.

### `tmux-sessions` (session picker)

Source: `home/.config/tmux/plugins/tmux-sessions/` (`tmux-sessions.tmux`, `scripts/tmux-sessions.sh`).

Press **Ctrl+Space** then **Space** to open the `sesh` + `fzf --tmux` popup with
section labels (`Search`, `Active Sessions`, `Preview`) and live previews.

- Default view lists only active local tmux sessions (`sesh list -i -t`); active `ssh/<host>` sessions show a yellow `󰣀` badge.
- As you type in default mode:
  - Starting the query with `ssh ` switches to SSH targets from `~/.zsh_history` (most recent first, preserving `user@host` like `root@host`), `~/.ssh/config`, and `~/.ssh/known_hosts`.
  - Any other query switches to active sessions + `zoxide` directories.
- Keybinds inside the picker (bottom footer updates based on the highlighted item):
  - Filters: `Ctrl+t` (tmux), `Ctrl+z` (`zoxide`), `Ctrl+a` (all), `Ctrl+s` (SSH targets from `~/.zsh_history`/`~/.bash_history`, `~/.ssh/config`, and `~/.ssh/known_hosts`)
  - Context `Ctrl+x`:
    - Active tmux session highlighted: kills the session
    - SSH host from `~/.ssh/known_hosts` highlighted: hides it from the SSH list by adding it to `~/.local/state/tmux-sessions/ignored-ssh-hosts` (no prompt; `known_hosts` is not modified). Remove a line from that file to show the host again.
    - Shell history SSH entry highlighted: removes matching entries from `~/.zsh_history` / `~/.bash_history` without a confirmation dialog
- Typing an existing directory path (including `~` / `~/...`) and pressing Enter opens a session there.
- Selecting an SSH host or typing `ssh <host>` (or `ssh:<host>`) and pressing Enter creates/switches to a dedicated local tmux session (`ssh/<host>`) running `ssh -t -- <host>` with `@ssh-host` set on the session.

### `tmux-ssh` (session-aware SSH splits)

Source: `home/.config/tmux/plugins/tmux-ssh/tmux-ssh.tmux` (no helper script, no remote tmux nesting).

| Keys after Ctrl+Space | Action |
|----------------------|--------|
| `%` | Side-by-side split; opens `ssh -t -- <host>` in `@ssh-host` sessions, local cwd otherwise |
| `"` | Top/bottom split; opens `ssh -t -- <host>` in `@ssh-host` sessions, local cwd otherwise |

Local tmux stays in charge (no nested remote tmux). Failed SSH panes remain visible
(`remain-on-exit failed`); close with `Ctrl+Space` then `x`, or retry with `:respawn-pane`.
Put ports, keys, and jump hosts in `~/.ssh/config`.

After rebuilding with `drs`, reload an existing tmux server with
`tmux source-file ~/.config/tmux/tmux.conf`.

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
