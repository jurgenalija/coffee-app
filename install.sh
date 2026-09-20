#!/bin/bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_INSTALL_DIR="$HOME/.local/bin"
TINYCAST_SCRIPTS_DIR="$HOME/.tinycast/scripts"
TINYCAST_EXTENSIONS_DIR="$HOME/Library/Application Support/com.tinycast.app/extensions/coffee"

echo "☕️ Installing Tinycast Coffee Extension & Menu Bar Agent..."

# 1. Compile coffee-bar if needed or recompile
echo "⚙️  Compiling native menu bar agent (coffee-bar)..."
CACHE_DIR="$(mktemp -d -t swift_cache_XXXXXX)"
swiftc -module-cache-path "$CACHE_DIR" -O "$SCRIPT_DIR/coffee-bar.swift" -o "$SCRIPT_DIR/coffee-bar"
rm -rf "$CACHE_DIR"
chmod +x "$SCRIPT_DIR/coffee-bar"
chmod +x "$SCRIPT_DIR/coffee"
echo "✅ Compilation successful!"

# 2. Install binaries to ~/.local/bin and ~/.tinycast/scripts
mkdir -p "$BIN_INSTALL_DIR"
mkdir -p "$TINYCAST_SCRIPTS_DIR"

cp "$SCRIPT_DIR/coffee-bar" "$BIN_INSTALL_DIR/coffee-bar"
cp "$SCRIPT_DIR/coffee" "$BIN_INSTALL_DIR/coffee"

cp "$SCRIPT_DIR/coffee-bar" "$TINYCAST_SCRIPTS_DIR/coffee-bar"
cp "$SCRIPT_DIR/coffee" "$TINYCAST_SCRIPTS_DIR/coffee"

chmod +x "$BIN_INSTALL_DIR/coffee-bar" "$BIN_INSTALL_DIR/coffee"
chmod +x "$TINYCAST_SCRIPTS_DIR/coffee-bar" "$TINYCAST_SCRIPTS_DIR/coffee"

echo "✅ Installed binaries to:"
echo "   - $BIN_INSTALL_DIR/coffee"
echo "   - $TINYCAST_SCRIPTS_DIR/coffee"

# 3. Install Extension into Tinycast application support
mkdir -p "$TINYCAST_EXTENSIONS_DIR"
mkdir -p "$TINYCAST_EXTENSIONS_DIR/assets"

cp "$SCRIPT_DIR/extension/package.json" "$TINYCAST_EXTENSIONS_DIR/package.json"
cp "$SCRIPT_DIR/extension/toggle.js" "$TINYCAST_EXTENSIONS_DIR/toggle.js"
cp "$SCRIPT_DIR/extension/status.js" "$TINYCAST_EXTENSIONS_DIR/status.js"
cp "$SCRIPT_DIR/extension/icon.png" "$TINYCAST_EXTENSIONS_DIR/icon.png"
cp -r "$SCRIPT_DIR/extension/assets/" "$TINYCAST_EXTENSIONS_DIR/assets/"

# 4. Install standalone Coffee.app to ~/Applications
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/Coffee.app"
cp -R "$SCRIPT_DIR/Coffee.app" "$HOME/Applications/Coffee.app"
echo "✅ Installed standalone launcher app to:"
echo "   - $HOME/Applications/Coffee.app"

echo ""
echo "================================================================="
echo "🎉 Installation Complete!"
echo "================================================================="
echo ""
echo "How to use with Tinycast:"
echo ""
echo "Option 1: As a Custom Command (Recommended for instant access)"
echo "  1. Open Tinycast Settings → Custom Commands."
echo "  2. Click 'Add Command'."
echo "  3. Name: Coffee"
echo "  4. Command: $BIN_INSTALL_DIR/coffee \$1"
echo "  5. (Optional) Add Argument: Name 'Duration', Optional: Yes."
echo "  Now typing 'Coffee' in Tinycast toggles keep-awake and the menu bar icon!"
echo ""
echo "Option 2: As a Tinycast Extension"
echo "  If Extensions are enabled in Tinycast Settings, 'Toggle Coffee' and"
echo "  'Coffee Status' will appear directly in your launcher search results."
echo ""
echo "Option 3: Directly via Terminal or Raycast"
echo "  $BIN_INSTALL_DIR/coffee toggle    # Toggle on/off"
echo "  $BIN_INSTALL_DIR/coffee on 1h     # Keep awake for 1 hour"
echo "  $BIN_INSTALL_DIR/coffee off       # Deactivate & remove from menu bar"
echo "  $BIN_INSTALL_DIR/coffee status    # Check status"
echo ""
echo "Behavior:"
echo "  • When ACTIVE: ☕️ icon appears in the macOS menu bar and Mac stays awake."
echo "  • When INACTIVE: The icon is completely removed from the menu bar."
echo "================================================================="
