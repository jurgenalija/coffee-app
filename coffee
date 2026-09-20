#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Coffee
# @raycast.mode compact
# @raycast.packageName System

# Optional parameters:
# @raycast.icon ☕️
# @raycast.argument1 { "type": "text", "placeholder": "Action or duration (toggle, on, off, 1h, 30m)", "optional": true }

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${COFFEE_STATE_DIR:-$HOME/.tinycast-coffee}"
PID_FILE="$STATE_DIR/coffee.pid"
JSON_FILE="$STATE_DIR/coffee.json"

# Locate the coffee-bar binary
find_binary() {
    if [[ -x "$SCRIPT_DIR/coffee-bar" ]]; then
        echo "$SCRIPT_DIR/coffee-bar"
    elif [[ -x "$HOME/.local/bin/coffee-bar" ]]; then
        echo "$HOME/.local/bin/coffee-bar"
    elif [[ -x "$HOME/.tinycast/scripts/coffee-bar" ]]; then
        echo "$HOME/.tinycast/scripts/coffee-bar"
    elif command -v coffee-bar >/dev/null 2>&1; then
        command -v coffee-bar
    else
        echo ""
    fi
}

is_running() {
    if [[ -f "$PID_FILE" ]]; then
        local pid
        pid=$(cat "$PID_FILE" 2>/dev/null || true)
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            return 0
        else
            # Stale PID file
            rm -f "$PID_FILE" "$JSON_FILE" 2>/dev/null || true
            return 1
        fi
    fi
    return 1
}

get_pid() {
    if is_running; then
        cat "$PID_FILE" 2>/dev/null || true
    fi
}

start_coffee() {
    local duration="${1:-0}"
    local binary
    binary=$(find_binary)

    if [[ -z "$binary" ]]; then
        echo "Error: coffee-bar binary not found. Please compile or run ./install.sh first."
        exit 1
    fi

    if is_running; then
        local current_pid
        current_pid=$(get_pid)
        if [[ -n "$1" && "$1" != "on" ]]; then
            # User specified a new duration, restart with it
            stop_coffee_silent
        else
            echo "☕️ Coffee is already active (PID $current_pid, menu bar icon shown)."
            return 0
        fi
    fi

    mkdir -p "$STATE_DIR"

    # Launch coffee-bar as detached background process (it displays the bottom-center HUD on launch)
    if [[ "$duration" != "0" && "$duration" != "on" && "$duration" != "indefinite" ]]; then
        nohup "$binary" --duration-string "$duration" --state-dir "$STATE_DIR" >/dev/null 2>&1 &
        local desc="$duration"
    else
        nohup "$binary" --duration 0 --state-dir "$STATE_DIR" >/dev/null 2>&1 &
        local desc="indefinitely"
    fi

    # Wait up to 1.5 seconds for process to launch and register PID
    local started=0
    for _ in {1..15}; do
        if is_running; then
            started=1
            break
        fi
        sleep 0.1
    done

    if [[ "$started" -eq 1 ]]; then
        local new_pid
        new_pid=$(get_pid)
        echo "☕️ Coffee enabled (PID $new_pid). Mac will stay awake ($desc)."
    else
        echo "Failed to start Coffee menu bar daemon."
        exit 1
    fi
}

stop_coffee_silent() {
    if is_running; then
        local pid
        pid=$(get_pid)
        if [[ -n "$pid" ]]; then
            kill -TERM "$pid" 2>/dev/null || true
            # Wait up to 1.5 seconds for graceful shutdown
            for _ in {1..15}; do
                if ! kill -0 "$pid" 2>/dev/null; then
                    break
                fi
                sleep 0.1
            done
            if kill -0 "$pid" 2>/dev/null; then
                kill -9 "$pid" 2>/dev/null || true
            fi
        fi
        rm -f "$PID_FILE" "$JSON_FILE" 2>/dev/null || true
    fi
}

stop_coffee() {
    if is_running; then
        stop_coffee_silent
        local binary
        binary=$(find_binary)
        if [[ -n "$binary" ]]; then
            # Show brief bottom-center HUD for deactivation (disappears after ~1s, no notification center)
            nohup "$binary" --show-hud "Coffee Deactivated" "Normal sleep restored" --icon "cup.and.saucer" >/dev/null 2>&1 &
        fi
        echo "☕️ Coffee deactivated. Menu bar icon removed."
    else
        echo "Coffee is not active."
    fi
}

toggle_coffee() {
    local duration="${1:-0}"
    if is_running; then
        stop_coffee
    else
        start_coffee "$duration"
    fi
}

status_coffee() {
    if is_running; then
        local pid
        pid=$(get_pid)
        echo "☕️ Coffee is ACTIVE (PID $pid)"
        echo "Menu bar icon: Visible"
        if [[ -f "$JSON_FILE" ]]; then
            local dur
            dur=$(grep -o '"durationSeconds": [0-9.]*' "$JSON_FILE" | awk '{print $2}' || true)
            if [[ -n "$dur" && "$dur" != "0" ]]; then
                echo "Duration: ${dur}s"
            else
                echo "Duration: Indefinite"
            fi
        fi
    else
        echo "☕️ Coffee is INACTIVE"
        echo "Menu bar icon: Not in menu bar"
    fi
}

# Parse argument
ACTION="${1:-toggle}"

case "$ACTION" in
    toggle)
        toggle_coffee "${2:-0}"
        ;;
    on|start)
        start_coffee "${2:-0}"
        ;;
    off|stop|deactivate|kill)
        stop_coffee
        ;;
    status)
        status_coffee
        ;;
    *)
        if [[ "$ACTION" =~ ^[0-9]+[smh]?$ ]]; then
            start_coffee "$ACTION"
        else
            echo "Usage: coffee [toggle|on|off|status|<duration>]"
            echo "Examples:"
            echo "  coffee toggle       Toggle keep-awake on/off"
            echo "  coffee on           Enable keep-awake indefinitely"
            echo "  coffee on 1h        Enable keep-awake for 1 hour"
            echo "  coffee 30m          Enable keep-awake for 30 minutes"
            echo "  coffee off          Disable keep-awake and remove menu bar icon"
            echo "  coffee status       Show current status"
        fi
        ;;
esac
