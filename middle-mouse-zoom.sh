#!/bin/bash
# Middle Mouse Button Zoom Script with Gesture Support (evsieve version)
# Quick click: Super+= (zoom in)
# Hold + drag down-right (toward 5 o'clock): Super+0 (reset zoom) - triggers immediately
#
# ALLOWLIST: Apps in middle-mouse-allowlist.json get native middle-click passthrough
#            (zoom features disabled). All other apps have middle-click blocked.
#
# Uses evsieve to grab the device and block middle-click from passing through.

DEVICE="/dev/input/by-id/usb-Kensington_Orbit_Fusion_Wireless_Trackball-event-mouse"
STATE_FILE="/tmp/middle-mouse-state"
ALLOWLIST_FILE="${HOME}/.local/bin/middle-mouse-allowlist.json"
HANDLER_SCRIPT="${HOME}/.local/bin/middle-mouse-handler.sh"
MOVE_THRESHOLD_X=50
MOVE_THRESHOLD_Y=50

cleanup() {
    rm -f "$STATE_FILE"
    # Kill any lingering mouse tracker
    pkill -f "middle-mouse-tracker" 2>/dev/null
    exit 0
}
trap cleanup SIGTERM SIGINT

rm -f "$STATE_FILE"
echo "idle 0 0" > "$STATE_FILE"

echo "Starting middle-mouse-zoom with evsieve..."
echo "Middle-click is blocked for all apps except those in allowlist."

# Export for handler
export STATE_FILE ALLOWLIST_FILE MOVE_THRESHOLD_X MOVE_THRESHOLD_Y

# Use evsieve to:
# 1. Grab the device exclusively
# 2. Use --hook to call handler on middle button press/release
# 3. Block BTN_MIDDLE from output (prevents passthrough)
# 4. Pass rel:x and rel:y through --print to track movement
# 5. Output all other events to a virtual device
evsieve \
    --input "$DEVICE" grab \
    --hook btn:middle:1 exec-shell="$HANDLER_SCRIPT press" \
    --hook btn:middle:0 exec-shell="$HANDLER_SCRIPT release" \
    --print rel:x rel:y \
    --block btn:middle \
    --output name="Kensington Orbit (filtered)" \
    2>/dev/null | "$HANDLER_SCRIPT" track
