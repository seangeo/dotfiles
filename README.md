# Sean's Dotfiles

Personal shell and terminal configuration for Fish shell with Tide prompt.

## What's Included

- **Fish shell** configuration with custom functions
- **Tide prompt** (v6) via Fisher package manager
- **Ghostty** terminal configuration (font, colours, keybindings)
- **Global git ignore** patterns
- **mise** tool versions and tasks
- **Claude Code** user-level instructions (`CLAUDE.md`, `RTK.md`), the status line script and the `plan-steps` mod
- **Rex** terminal config (`rex/init.lua`): ticket sessions, PR review sessions, and the extensions it requires
- Custom aliases: `gs` (git status), `gc` (git commit), `vim` (nvim), `icat` (kitten icat)

## Requirements

Install these first. `install.sh` does not install them. It prints `MISSING: <tool>` for each one it cannot find.

```bash
brew install fish git jq gh neovim hunk tuicr rtk
```

Also install Ghostty, mise, Claude Code and Rex.

`rex/init.lua` runs `/opt/homebrew/bin/fish` and `/opt/homebrew/bin/gh`. This assumes Homebrew on Apple silicon.

## Setup on New Machine

```bash
# Clone the repo
git clone <repo-url> ~/dotfiles
cd ~/dotfiles

# Create symlinks, enable the mod, clone the Rex extensions, install the hunk skill
./install.sh

# Install Fisher and Tide
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish -o ~/.config/fish/functions/fisher.fish
fish -c "fisher install jorgebucaran/fisher ilancosman/tide@v6"

# Configure Tide prompt
tide configure
```

Run `rtk init -g --hook-only --auto-patch` once to add the rtk hook to `~/.claude/settings.json`. This leaves `CLAUDE.md` and `RTK.md` as they are. Do not run `rtk init -g` without these flags: it writes `RTK.md` and appends `@RTK.md` to `CLAUDE.md`. Both are symlinks into this repo.

## Update an Existing Machine

```bash
cd ~/dotfiles
git pull
./install.sh
```

`install.sh` is safe to run again. It adds links and settings that are new, and it reloads the Rex config. The Rex server keeps the config it read at start. When Rex is not on `PATH`, run `rex config reload` yourself after you pull a change to `rex/init.lua`.

Run `./install.sh` again after you upgrade hunk. This refreshes the `hunk-review` skill.

## What Gets Symlinked

- `~/.config/fish/` → `~/dotfiles/fish/`
- `~/.config/git/` → `~/dotfiles/git/`
- `~/.config/ghostty/` → `~/dotfiles/ghostty/`
- `~/.config/mise/config.toml` → `~/dotfiles/mise-global/config.toml`
- `~/.claude/CLAUDE.md` → `~/dotfiles/claude/CLAUDE.md`
- `~/.claude/RTK.md` → `~/dotfiles/claude/RTK.md`
- `~/.claude/statusline-command.sh` → `~/dotfiles/claude/statusline-command.sh`
- `~/.config/rex/init.lua` → `~/dotfiles/rex/init.lua`

`install.sh` also does these things, which are not symlinks:

- Sets `env.CLAUDE_CODE_PLUGIN_DIRS` in `~/.claude/settings.json` to `claude/mods/plan-steps`. It leaves a different existing value alone and prints `SKIP`.
- Clones `evgeny-golubev/rex-extensions` to `~/.config/rex/extensions`. It leaves an existing directory alone.
- Copies the `hunk-review` skill from `hunk skill show` to `~/.claude/skills/hunk-review/SKILL.md`.

The mise, Rex and Claude entries link single files. `~/.claude` holds session data
and `~/.config/mise` holds files mise manages, so those directories stay real.
The mise directory is `mise-global`, not `mise`: mise reads `./mise/config.toml`
as a project config when run inside the repo.

## Notes

- `fish_variables` is ignored to prevent git noise from Tide's prompt cache
- Use `tide configure` to recreate your prompt theme on new machines
- `install.sh` skips any `~/.config` entry that is a real directory rather than
  a symlink. Move the existing one aside and re-run to adopt it.
- Ghostty reloads its config with `cmd+shift+,`

