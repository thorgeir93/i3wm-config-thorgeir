#!/usr/bin/env bash
# dock-power-watch — warn when the laptop is docked (external display attached)
# but NOT charging. In that state HP's firmware locks the CPU to ~200 MHz,
# which is the source of the "docked = laggy" slowdown.
#
# Autostarted from i3. Logic: alert only on state *transitions* so it never spams.

POLL=15                       # seconds between checks
AC=/sys/class/power_supply/AC/online

ac_online() { [ "$(cat "$AC" 2>/dev/null)" = "1" ]; }

docked() {
  # docked == any non-eDP connector reports "connected" (DP/HDMI via the dock)
  for s in /sys/class/drm/card*/card*-{DP,HDMI}*/status; do
    [ -f "$s" ] || continue
    [ "$(cat "$s" 2>/dev/null)" = "connected" ] && return 0
  done
  return 1
}

# peak current core frequency in MHz (sanity figure for the recovery message)
peak_mhz() {
  cat /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq 2>/dev/null \
    | sort -n | tail -1 | awk '{printf "%d", $1/1000}'
}

last="ok"   # ok | bad
while true; do
  if docked && ! ac_online; then
    state="bad"
  else
    state="ok"
  fi

  if [ "$state" != "$last" ]; then
    if [ "$state" = "bad" ]; then
      notify-send -u critical -a "dock-power" -i battery-caution \
        "⚠ Docked but NOT charging" \
        "Laptop is on battery while docked — the CPU will be locked to ~200 MHz (severe lag).\nCheck the dock power brick / USB-C cable, or plug the HP charger in directly."
    else
      notify-send -u normal -a "dock-power" -i battery-good \
        "✓ Power restored" \
        "Charging detected. CPU is back to full speed (peak $(peak_mhz) MHz)."
    fi
    last="$state"
  fi

  sleep "$POLL"
done
