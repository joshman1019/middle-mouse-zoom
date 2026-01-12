#!/bin/bash
# Handler script for middle-mouse-zoom evsieve hooks
# Called by evsieve with argument: "press", "release", or "track"

STATE_FILE="${STATE_FILE:-/tmp/middle-mouse-state}"
ALLOWLIST_FILE="${ALLOWLIST_FILE:-${HOME}/.local/bin/middle-mouse-allowlist.json}"
MOVE_THRESHOLD_X="${MOVE_THRESHOLD_X:-50}"
MOVE_THRESHOLD_Y="${MOVE_THRESHOLD_Y:-50}"

# Load allowlist
load_allowlist() {
    if [ -f "$ALLOWLIST_FILE" ]; then
        grep -oP '(?<=")[^"]+(?=")' "$ALLOWLIST_FILE" | grep -v "description\|allowlist" | tr '\n' '|' | sed 's/|$//'
    fi
}

ALLOWLIST_CACHE=$(load_allowlist)

# Check if focused window's process is in allowlist
is_allowlisted_app() {
    [ -z "$ALLOWLIST_CACHE" ] && return 1
    
    local window_id=$(xdotool getactivewindow 2>/dev/null)
    [ -z "$window_id" ] && return 1
    
    local pid=$(xdotool getwindowpid "$window_id" 2>/dev/null)
    [ -z "$pid" ] && return 1
    
    local proc_name=$(cat /proc/"$pid"/comm 2>/dev/null)
    [ -z "$proc_name" ] && return 1
    
    echo "$proc_name" | grep -qiE "$ALLOWLIST_CACHE"
}

send_middle_click() {
    ydotool click 0xC0002
}

check_and_trigger_gesture() {
    local cur_x=$1
    local cur_y=$2
    
    if [ "$cur_x" -gt "$MOVE_THRESHOLD_X" ] && [ "$cur_y" -gt "$MOVE_THRESHOLD_Y" ]; then
        # Reset zoom: Super+0
        ydotool key 125:1 11:1 11:0 125:0
        return 0
    fi
    return 1
}

case "$1" in
    press)
        if is_allowlisted_app; then
            echo "allowlisted 0 0" > "$STATE_FILE"
        else
            echo "pressed 0 0" > "$STATE_FILE"
        fi
        ;;
    release)
        read -r state cur_x cur_y < "$STATE_FILE" 2>/dev/null
        
        if [ "$state" = "allowlisted" ]; then
            send_middle_click
        elif [ "$state" = "pressed" ] || [ "$state" = "dragging" ]; then
            # Only zoom in if minimal movement (not a drag gesture)
            if [ "$cur_x" -gt "-$MOVE_THRESHOLD_X" ] && [ "$cur_x" -lt "$MOVE_THRESHOLD_X" ] && \
               [ "$cur_y" -gt "-$MOVE_THRESHOLD_Y" ] && [ "$cur_y" -lt "$MOVE_THRESHOLD_Y" ]; then
                # Zoom in: Super+=
                ydotool key 125:1 13:1 13:0 125:0
            fi
        fi
        # If state was "triggered", gesture already executed - do nothing
        
        echo "idle 0 0" > "$STATE_FILE"
        ;;
    track)
        # Track mouse movement from evsieve --print output
        # Format: Event:  type:code = rel:x          value = 5           domain = ...
        while read -r line; do
            read -r state cur_x cur_y < "$STATE_FILE" 2>/dev/null
            
            # Skip if idle, allowlisted, or already triggered
            [ "$state" = "idle" ] && continue
            [ "$state" = "allowlisted" ] && continue
            [ "$state" = "triggered" ] && continue
            
            if echo "$line" | grep -q "rel:x"; then
                rel_x=$(echo "$line" | grep -oP 'value\s*=\s*\K-?[0-9]+')
                [ -z "$rel_x" ] && continue
                new_x=$((cur_x + rel_x))
                
                if check_and_trigger_gesture "$new_x" "$cur_y"; then
                    echo "triggered $new_x $cur_y" > "$STATE_FILE"
                else
                    echo "dragging $new_x $cur_y" > "$STATE_FILE"
                fi
            elif echo "$line" | grep -q "rel:y"; then
                rel_y=$(echo "$line" | grep -oP 'value\s*=\s*\K-?[0-9]+')
                [ -z "$rel_y" ] && continue
                new_y=$((cur_y + rel_y))
                
                if check_and_trigger_gesture "$cur_x" "$new_y"; then
                    echo "triggered $cur_x $new_y" > "$STATE_FILE"
                else
                    echo "dragging $cur_x $new_y" > "$STATE_FILE"
                fi
            fi
        done
        ;;
esac
