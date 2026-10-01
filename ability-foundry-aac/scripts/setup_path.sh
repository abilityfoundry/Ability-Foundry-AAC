#!/bin/bash

# Setup script to enable automatic FontAwesome icon sync for any Flutter build
# This adds the project's Flutter wrapper to your PATH

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "🔧 Setting up automatic FontAwesome icon sync for Flutter builds"
echo "=============================================================="

# Create shell configuration
SHELL_CONFIG=""
if [ -n "$ZSH_VERSION" ]; then
    SHELL_CONFIG="$HOME/.zshrc"
elif [ -n "$BASH_VERSION" ]; then
    SHELL_CONFIG="$HOME/.bashrc"
else
    echo "⚠️  Unknown shell. You may need to manually add the path."
    SHELL_CONFIG="$HOME/.profile"
fi

# Add to PATH if not already present
PATH_EXPORT="export PATH=\"$SCRIPT_DIR:\$PATH\""

if [ -f "$SHELL_CONFIG" ] && ! grep -q "$SCRIPT_DIR" "$SHELL_CONFIG"; then
    echo "" >> "$SHELL_CONFIG"
    echo "# Ability Foundry AAC Flutter wrapper with FontAwesome integration" >> "$SHELL_CONFIG"
    echo "$PATH_EXPORT" >> "$SHELL_CONFIG"
    echo "✅ Added Flutter wrapper to $SHELL_CONFIG"
else
    echo "ℹ️  Flutter wrapper already in PATH or config not found"
fi

echo ""
echo "🎉 Setup complete!"
echo ""
echo "Now you can use:"
echo "  flutter build ios     # Will auto-fetch FontAwesome icons"
echo "  flutter build apk     # Will auto-fetch FontAwesome icons"
echo "  flutter build web     # Will auto-fetch FontAwesome icons"
echo ""
echo "To activate in current session, run:"
echo "  source $SHELL_CONFIG"
echo "Or restart your terminal."