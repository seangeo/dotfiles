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

echo "Dotfiles symlinks created successfully!"