#!/bin/bash

# Dotfiles installation script
# Creates symlinks from ~/.config to dotfiles directory

# Get the directory where this script is located
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Setting up dotfiles symlinks..."
echo "Dotfiles directory: $DOTFILES_DIR"

# Create ~/.config if it doesn't exist
mkdir -p ~/.config

# Link $DOTFILES_DIR/<name> to ~/.config/<name>.
# Skips real directories so an existing config is never clobbered, and so
# `ln -s` can't quietly nest the link inside it.
link_config() {
    name="$1"
    target="$HOME/.config/$name"

    if [ -d "$target" ] && [ ! -L "$target" ]; then
        echo "SKIP: $target is a real directory. Move it aside, then re-run."
        return
    fi

    ln -sfn "$DOTFILES_DIR/$name" "$target"
    echo "$name config: $target -> $DOTFILES_DIR/$name"
}

# Link $DOTFILES_DIR/<src> to <target>, a single file.
# Used where the target directory also holds runtime state (~/.claude) or
# files the tool manages itself (~/.config/mise), so the directory stays real.
# Skips real files so an existing config is never clobbered.
link_file() {
    src="$DOTFILES_DIR/$1"
    target="$2"

    if [ -e "$target" ] && [ ! -L "$target" ]; then
        echo "SKIP: $target is a real file. Move it aside, then re-run."
        return
    fi

    mkdir -p "$(dirname "$target")"
    ln -sfn "$src" "$target"
    echo "$1: $target -> $src"
}

# Create symlinks
link_config fish
link_config git
link_config ghostty
link_file mise-global/config.toml ~/.config/mise/config.toml
link_file rex/init.lua ~/.config/rex/init.lua
link_file claude/CLAUDE.md ~/.claude/CLAUDE.md
link_file claude/RTK.md ~/.claude/RTK.md
link_file claude/statusline-command.sh ~/.claude/statusline-command.sh

# Enable the plan-steps mod. Claude Code loads it from CLAUDE_CODE_PLUGIN_DIRS
# in ~/.claude/settings.json. That file also holds machine-specific settings,
# so set only this one key. Leave a different existing value alone.
enable_plan_steps_mod() {
    dir="$DOTFILES_DIR/claude/mods/plan-steps"
    settings="$HOME/.claude/settings.json"

    if ! command -v jq >/dev/null 2>&1; then
        echo "SKIP: plan-steps mod needs jq. Install jq, then re-run."
        return
    fi

    mkdir -p "$HOME/.claude"
    [ -f "$settings" ] || echo '{}' > "$settings"

    current="$(jq -r '.env.CLAUDE_CODE_PLUGIN_DIRS // ""' "$settings")"
    expanded="${current/#\~/$HOME}"
    if [ "$expanded" = "$dir" ]; then
        echo "plan-steps mod: already enabled"
    elif [ -n "$current" ]; then
        echo "SKIP: CLAUDE_CODE_PLUGIN_DIRS is '$current'. Add $dir by hand."
    else
        tmp="$(mktemp)"
        jq --arg dir "$dir" '.env = ((.env // {}) + {CLAUDE_CODE_PLUGIN_DIRS: $dir})' \
            "$settings" > "$tmp" && cat "$tmp" > "$settings"
        rm -f "$tmp"
        echo "plan-steps mod: enabled in $settings"
    fi
}

# Clone the Rex extensions that rex/init.lua requires. Never touch a clone that
# exists: it can hold local commits.
install_rex_extensions() {
    target="$HOME/.config/rex/extensions"

    if [ -d "$target" ]; then
        echo "rex extensions: $target exists, left as it is"
    elif command -v git >/dev/null 2>&1; then
        git clone https://github.com/evgeny-golubev/rex-extensions "$target"
    else
        echo "SKIP: rex extensions need git. Install git, then re-run."
    fi
}

# Copy the hunk-review skill from the installed hunk, so it matches the
# version of the hunk CLI. Run again after a hunk upgrade.
install_hunk_skill() {
    target="$HOME/.claude/skills/hunk-review/SKILL.md"

    if ! command -v hunk >/dev/null 2>&1; then
        echo "SKIP: hunk-review skill needs hunk. Install hunk, then re-run."
        return
    fi

    tmp="$(mktemp)"
    if hunk skill show hunk-review > "$tmp" && [ -s "$tmp" ]; then
        mkdir -p "$(dirname "$target")"
        cat "$tmp" > "$target"
        echo "hunk-review skill: $target"
    else
        echo "SKIP: hunk skill show hunk-review failed."
    fi
    rm -f "$tmp"
}

enable_plan_steps_mod
install_rex_extensions
install_hunk_skill

# The Rex server keeps the config it read at start. Make it read init.lua again.
if command -v rex >/dev/null 2>&1; then
    rex config reload >/dev/null 2>&1 && echo "rex: config reloaded"
fi

# Warn about tools that the configs call and that this script does not install.
for tool in fish git jq gh nvim hunk tuicr claude rtk; do
    command -v "$tool" >/dev/null 2>&1 || echo "MISSING: $tool (see Requirements in README.md)"
done

echo "Dotfiles setup finished!"