# Rebuild

Apply configuration changes with `drs` (**darwin rebuild switch**).
`drs` is defined in `home/shell.nix`.

## Commands

```bash
drs
```

## Equivalent manual command

```bash
sudo darwin-rebuild switch --flake "$HOME/.dots#workstation"
```

## When to rebuild

Rebuild after you:

- Edit `flake.nix`, `home/liempo.nix`, or `system/configuration.nix`
- Add or remove home-manager packages
- Change shell functions, git/SSH config, or files under `home/.config/`

## Validate without applying

```bash
nix build .#darwinConfigurations.workstation.config.system.build.toplevel
```

This command creates a `result` symlink in the repo root.
The symlink is gitignored. Remove it with `rm result` when you finish.
