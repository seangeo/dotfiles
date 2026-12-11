# Sean's Dotfiles

Personal shell and terminal configuration for Fish shell with Tide prompt.

## What's Included

- **Fish shell** configuration with custom functions
- **Tide prompt** (v6) via Fisher package manager
- **Ghostty** terminal configuration (font, colours, keybindings)
- **Global git ignore** patterns
- **mise** tool versions and tasks
- **Claude Code** user-level instructions (`CLAUDE.md`, `RTK.md`) and the status line script
- Custom aliases: `gs` (git status), `gc` (git commit), `vim` (nvim), `icat` (kitten icat)

## Setup on New Machine

```bash
# Clone the repo
git clone <repo-url> ~/dotfiles
cd ~/dotfiles

# Create symlinks
./install.sh

# Install Fisher and Tide
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish -o ~/.config/fish/functions/fisher.fish
exec fish -c "fisher install jorgebucaran/fisher"
exec fish -c "fisher install ilancosman/tide@v6"

# Configure Tide prompt
tide configure
```

## What Gets Symlinked

- `~/.config/fish/` → `~/dotfiles/fish/`
- `~/.config/git/` → `~/dotfiles/git/`
- `~/.config/ghostty/` → `~/dotfiles/ghostty/`
- `~/.config/mise/config.toml` → `~/dotfiles/mise-global/config.toml`
- `~/.claude/CLAUDE.md` → `~/dotfiles/claude/CLAUDE.md`
- `~/.claude/RTK.md` → `~/dotfiles/claude/RTK.md`
- `~/.claude/statusline-command.sh` → `~/dotfiles/claude/statusline-command.sh`

The mise and Claude entries link single files. `~/.claude` holds session data
and `~/.config/mise` holds files mise manages, so those directories stay real.
The mise directory is `mise-global`, not `mise`: mise reads `./mise/config.toml`
as a project config when run inside the repo.

## Notes

- `fish_variables` is ignored to prevent git noise from Tide's prompt cache
- Use `tide configure` to recreate your prompt theme on new machines
- `install.sh` skips any `~/.config` entry that is a real directory rather than
  a symlink. Move the existing one aside and re-run to adopt it.
- Ghostty reloads its config with `cmd+shift+,`

