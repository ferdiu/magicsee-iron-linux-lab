#!/bin/sh
# iron-led-status.sh — drive the IRON+ front-panel LEDs from connman state.
#   online    -> blue + red (violet)
#   connecting (ready/association/configuration) -> blue only
#   no connection (idle/failure/offline) -> red only
# Run periodically via iron-led-status.timer (every 5 s).
BLUE=/sys/class/leds/iron-plus:blue:power/brightness
RED=/sys/class/leds/iron-plus:red:aux/brightness

[ -w "$BLUE" ] && [ -w "$RED" ] || exit 0

state=$(connmanctl state 2>/dev/null | awk '/^  State = / {print $3}')

case "$state" in
  online)
    echo 1 > "$BLUE"; echo 1 > "$RED" ;;
  ready|association|configuration)
    echo 1 > "$BLUE"; echo 0 > "$RED" ;;
  *)
    echo 0 > "$BLUE"; echo 1 > "$RED" ;;
esac
