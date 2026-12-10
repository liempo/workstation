# Documentation

Nix-darwin dotfiles for one macOS workstation (`aarch64-darwin`).

Agents start at [AGENTS.md](../AGENTS.md). That file is the router and lists the hard rules.

## Repo layout

| Path | Purpose |
|------|---------|
| `flake.nix` | Flake inputs and darwin configuration |
| `system/configuration.nix` | System packages, Homebrew casks, fonts, Stage Manager / native tiling, ⌘Esc Stage Manager toggle, Tinycast shortcuts |
| `home/liempo.nix` | Home-manager entry: imports and XDG links |
| `home/git.nix` | Multi-account git, SSH defaults, key auto-load |
| `home/shell.nix` | Zsh, helpers (`drs`, `tat`), fzf/zoxide/direnv |
| `home/packages.nix` | User packages (nodejs, bun, deno) |
| `home/kvm.nix` | UGreen USB Switch KVM watcher (`m1ddc` + display mirror) |
| `home/.config/` | Neovim, tmux, Ghostty config files |
| `home/.ideavimrc` | IntelliJ/IdeaVim keybindings |

## Flake outputs

| Output | Use |
|--------|-----|
| `#workstation` | Default rebuild. Config files come from the Nix store (read-only). |

Rebuild with the `drs` shell function. See [workflows/rebuild.md](workflows/rebuild.md).

## Workflows

| Doc | Topic |
|-----|-------|
| [development.md](workflows/development.md) | Project directory layout |
| [git.md](workflows/git.md) | Multi-account SSH and commit identity |
| [toolchains.md](workflows/toolchains.md) | Node, Bun, Deno, direnv |
| [rebuild.md](workflows/rebuild.md) | `drs` and how to apply changes |
| [shell.md](workflows/shell.md) | Shell helpers (`drs`, `tat`), tmux |
| [syncthing.md](workflows/syncthing.md) | Sync `~/Box` with devstation |
| [kvm.md](workflows/kvm.md) | UGreen USB Switch DDC/CI monitor switching |
| [launchd.md](workflows/launchd.md) | Launchd labels in System Settings |
| [neovim.md](workflows/neovim.md) | Editor setup and LSP |
