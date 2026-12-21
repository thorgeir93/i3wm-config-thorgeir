#!/usr/bin/env bash
# i3_output_watcher.sh — keep the display setup correct across monitor sleep/wake.
#
# When the external monitor drops its link (standby, cable or dock blip) X removes
# the output and i3 evacuates every workspace onto the laptop panel. Two separate
# things then fail to happen when the monitor comes back:
#
#   1. autorandr does not necessarily re-run. udev fires
#      `systemctl start --no-block autorandr.service` on every DRM change, but a
#      monitor waking up emits a burst of them: the first is handled while the
#      connector still reads "disconnected" (so the laptop-only profile wins) and
#      later ones land while that oneshot is still running, where systemd folds
#      them into the in-flight job rather than starting a fresh one. Observed end
#      state: `autorandr --detected` says homeoffice while `--current` says
#      laptop, and nothing ever re-evaluates.
#
#   2. i3 does not move the workspaces back, because output assignments are only
#      applied when a workspace is created.
#
# So rather than trusting a single hotplug run, watch i3's own `output` event —
# it fires on any RandR change no matter who caused it (autorandr, a manual
# xrandr, a monitor waking up). Debounce the burst, re-apply the profile that
# matches what is actually plugged in, then put the workspaces back.
#
# Started from i3 with `exec_always`; flock keeps it a singleton across reloads.

set -uo pipefail

here="$(dirname "$(readlink -f "$0")")"
place="$here/i3_place_workspaces.sh"
lock="${XDG_RUNTIME_DIR:-/tmp}/i3_output_watcher.lock"
debounce=2      # seconds of quiet before acting on a burst of events

command -v i3-msg >/dev/null 2>&1 || exit 0

# A plain i3 reload re-runs exec_always while the previous watcher is still
# alive; that one keeps the lock and this one just exits.
exec 9>"$lock"
flock -n 9 || exit 0

reconcile() {
    # Re-apply the profile matching what is actually connected. autorandr skips
    # this by itself when the detected profile is already the loaded one.
    command -v autorandr >/dev/null 2>&1 && autorandr --change >/dev/null 2>&1
    [ -x "$place" ] && "$place"
}

# We are spawned in the middle of an i3 (re)load, when the IPC socket can still
# refuse connections. Let it finish, then reconcile once in case i3 came up
# already docked.
sleep 3
reconcile

# Outer loop: `i3-msg -t subscribe` returns when the IPC connection goes away,
# which happens on every i3 restart. Reconnect rather than dying, so a restart
# cannot silently leave the session unwatched.
fails=0
while :; do
    if i3-msg -t get_version >/dev/null 2>&1; then
        fails=0
        i3-msg -t subscribe -m '["output"]' 2>/dev/null | while IFS= read -r _; do
            # Swallow the rest of the burst; act once events have gone quiet.
            while IFS= read -r -t "$debounce" _; do :; done
            reconcile
        done
    else
        fails=$((fails + 1))
        [ "$fails" -ge 10 ] && exit 0   # i3 is gone for good, not just restarting
    fi
    sleep 2
done
