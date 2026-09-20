# Coffee Script Extension for Tinycast ☕️

A lightweight, native keep-awake extension for **[Tinycast](https://github.com/abue-ammar/tinycast)** (and Raycast).

## Features

- ☕️ **Dynamic Menu Bar Icon**:
  - **When ENABLED**: Immediately places a native coffee cup icon (`cup.and.saucer.fill` SF Symbol / ☕️) in your macOS menu bar and prevents display/system sleep using native macOS power assertions (`IOPMAssertion`).
  - **When INACTIVE**: The icon is **completely removed from the menu bar**.
- 🔔 **Subtle Floating HUD Overlay**:
  - Shows a brief, elegant translucent capsule at the **middle bottom of the screen** when toggled.
  - Automatically fades away after 1 second.
  - **Does NOT pollute or stay in macOS Notification Center**.
- ⏱ **Flexible Durations**: Keep awake indefinitely, or specify presets like `15m`, `30m`, `1h`, `2h`, `4h`.
- 🖱 **Interactive Menu Bar Dropdown**: Click the menu bar icon while active to view remaining time, switch duration presets, or click **"Deactivate Coffee"** to immediately quit and remove the icon.
- ⚡️ **Zero Bloat, Zero Dependencies**: Pure native Swift & POSIX shell. Instant execution with no background Node/Electron runtime.
- 🎯 **3-in-1 Integration**:
  1. **Tinycast Custom Command** (instant keyboard launcher integration)
  2. **Tinycast / Raycast Extension** (`no-view` mode extension package)
  3. **Raycast Script Command** (supports Raycast script directory with `@raycast` headers)

---

## Installation

Run the included install script:

```bash
cd /Users/jurgen/Documents/coffee-app-gemini
./install.sh
```

This compiles the native `coffee-bar` agent and installs `coffee` into `~/.local/bin` and `~/.tinycast/scripts`.

---

## Setting Up in Tinycast

### Method 1: Tinycast Custom Command (Recommended)

Tinycast features native **Custom Commands** that run with zero latency:

1. Open **Tinycast Settings** (`⌘,`).
2. Navigate to **Custom Commands**.
3. Ensure **Custom Commands** is enabled.
4. Click **Add Command**:
   - **Name**: `Coffee`
   - **Command**: `~/.local/bin/coffee $1`
   - **Load shell environment**: Off (or On if using customized PATH)
   - **Arguments** *(Optional)*:
     - Argument 1: `Duration` (Optional)
5. *(Optional)* Assign a **Global Hotkey** in Tinycast (e.g. `⌥ + C`).

Now, open Tinycast and type `Coffee` + `Enter`:
- If inactive: ☕️ appears in the menu bar and your Mac stays awake.
- If active: ☕️ disappears from the menu bar and sleep is restored.
- You can also type `Coffee` and pass an argument like `1h` or `30m`!

---

### Method 2: Tinycast Extension

If you have enabled **Extensions** in Tinycast Settings:
- The installer automatically registers the extension in `~/Library/Application Support/com.tinycast.app/extensions/coffee`.
- In Tinycast, you will see:
  - **Toggle Coffee**: Toggles sleep prevention and shows/hides the menu bar icon.
  - **Coffee Status**: Displays current state.

---

### Method 3: Coffee.app (Standalone Launcher App)

You can also use the standalone [`Coffee.app`](file:///Users/jurgen/Documents/coffee-app-gemini/Coffee.app):
- Double-click **Coffee.app** in Finder (or launch it from Spotlight, Launchpad, or your Dock).
- It immediately toggles Coffee on/off, shows the bottom HUD, updates the menu bar icon, and closes without leaving an empty window or lingering Dock icon (`LSUIElement`).
- You can drag `Coffee.app` into `/Applications` or keep it on your Desktop.

---

### Method 4: CLI & Raycast Script Command

You can also run it directly from your terminal or add it to Raycast Script Commands:

```bash
coffee toggle       # Toggles keep-awake on/off
coffee on           # Keeps awake indefinitely
coffee on 1h        # Keeps awake for 1 hour
coffee on 30m       # Keeps awake for 30 minutes
coffee off          # Deactivates and removes menu bar icon
coffee status       # Shows active state & PID
```

---

## How It Works Under the Hood

```
   Tinycast Launcher / Hotkey / CLI
                 │
                 ▼
         coffee (Controller)
                 │
     ┌───────────┴───────────┐
  [Toggle On]             [Toggle Off]
     │                       │
     ▼                       ▼
coffee-bar (Swift)      Send SIGTERM to PID
  • IOPMAssertion on      • Release IOPMAssertion
  • NSStatusItem added    • Remove NSStatusItem from menu bar
  • ☕️ Icon visible       • Icon disappears & process exits
```

- **Power Assertion**: Uses Apple's `IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep, ...)` which prevents both display sleep and system sleep without spinning CPU cycles.
- **Menu Bar Accessory**: Uses `NSApplication.setActivationPolicy(.accessory)` and `NSStatusBar.system.statusItem(...)`. When inactive, the process terminates and the item is cleanly removed from the macOS status bar.
- **Safety**: Clean signal traps (`SIGTERM`, `SIGINT`) guarantee no orphaned assertions or stale menu bar items remain if killed.

---

## File Structure

- `coffee`: Executable CLI controller and Raycast Script Command.
- `coffee-bar.swift`: Native Swift AppKit daemon managing the menu bar item and power assertion.
- `coffee-bar`: Compiled 64-bit native ARM64 Mach-O binary.
- `extension/`: Tinycast / Raycast native extension bundle.
  - `package.json`: Extension manifest (`no-view` commands).
  - `toggle.js`: Prebuilt command for toggling with toast notifications.
  - `status.js`: Prebuilt command for status check.
  - `icon.png`: Extension icon.
- `install.sh`: Installer script.
