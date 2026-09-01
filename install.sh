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

# Create symlinks
link_config fish
link_config git
link_config ghostty

echo "Dotfiles symlinks created successfully!"