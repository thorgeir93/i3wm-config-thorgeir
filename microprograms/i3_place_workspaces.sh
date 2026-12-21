#!/usr/bin/env bash
# i3_place_workspaces.sh — move every workspace back onto the output it is
# assigned to in the i3 config.
#
# i3 only honours `workspace <n> output <o1> <o2> ...` at the moment a workspace
# is *created*. Workspaces that already exist stay where they are, so plugging in
# a monitor — or a monitor dropping its link when it sleeps and coming back —
# leaves the whole session piled on the laptop panel.
#
# The assignments in ~/.config/i3/config are the single source of truth: this
# parses them, resolves each output list against the outputs that are active
# right now (first match wins, the same rule i3 itself uses), and moves any
# workspace that ended up on the wrong screen. Idempotent and silent when there
# is nothing to do.
#
# Called from: autorandr postswitch.d hook, i3_output_watcher.sh, $mod+Shift+m.
#
# Usage: i3_place_workspaces.sh [-n|--dry-run] [-v|--verbose]

set -uo pipefail

config="${XDG_CONFIG_HOME:-$HOME/.config}/i3/config"
lock="${XDG_RUNTIME_DIR:-/tmp}/i3_place_workspaces.lock"
dry=0
verbose=0

for arg in "$@"; do
    case "$arg" in
        -n|--dry-run) dry=1; verbose=1 ;;
        -v|--verbose) verbose=1 ;;
        -h|--help)    sed -n '2,18p' "$0"; exit 0 ;;
        *) echo "unknown option: $arg" >&2; exit 2 ;;
    esac
done

say() { [ "$verbose" -eq 1 ] && echo "$*"; return 0; }

command -v i3-msg >/dev/null 2>&1 || exit 0
command -v jq     >/dev/null 2>&1 || exit 0
[ -r "$config" ] || { echo "cannot read $config" >&2; exit 1; }

# Serialise against the other callers — the autorandr hook and the output
# watcher can easily fire within the same second.
exec 9>"$lock"
flock -w 20 9 || exit 0

# --- which outputs are live right now ------------------------------------
outputs_json=$(i3-msg -t get_outputs 2>/dev/null) || exit 0
mapfile -t active < <(printf '%s' "$outputs_json" | jq -r '.[] | select(.active) | .name')
[ "${#active[@]}" -gt 0 ] || exit 0
say "active outputs: ${active[*]}"

is_active() {
    local o
    for o in "${active[@]}"; do [ "$o" = "$1" ] && return 0; done
    return 1
}

# --- read the assignments out of the i3 config ---------------------------
declare -A ivar=()   # i3 variable -> value (may expand to several tokens)
declare -A want=()   # "name:6" / "num:6" -> target output

# i3 variables are plain textual substitution, so resolve them the same way.
expand() {
    local s="$1" out tok i
    for ((i = 0; i < 5; i++)); do
        out=""
        for tok in $s; do
            if [[ "$tok" == \$* && -n "${ivar[$tok]:-}" ]]; then
                out+="${ivar[$tok]} "
            else
                out+="$tok "
            fi
        done
        out="${out% }"
        [ "$out" = "$s" ] && break
        s="$out"
    done
    printf '%s' "$s"
}

# Pass 1: collect `set $var value`.
while IFS= read -r line; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    if [[ "$line" =~ ^[[:space:]]*set[[:space:]]+(\$[^[:space:]]+)[[:space:]]+(.*)$ ]]; then
        value="${BASH_REMATCH[2]%$'\r'}"
        value="${value%"${value##*[![:space:]]}"}"      # strip trailing whitespace
        ivar["${BASH_REMATCH[1]}"]="$value"
    fi
done < "$config"

# Pass 2: collect `workspace <ws> output <o1> <o2> ...` and pick the first
# output in each list that is actually active.
while IFS= read -r line; do
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*workspace[[:space:]]+(.+)[[:space:]]+output[[:space:]]+(.+)$ ]] || continue

    ws=$(expand "${BASH_REMATCH[1]}")
    outs=$(expand "${BASH_REMATCH[2]}")

    kind=name
    if [[ "$ws" =~ ^number[[:space:]]+(.*)$ ]]; then
        kind=num
        ws="${BASH_REMATCH[1]}"
    fi
    ws="${ws#\"}"; ws="${ws%\"}"

    for o in $outs; do
        if is_active "$o"; then
            want["$kind:$ws"]="$o"
            say "assign  $ws -> $o   (list: $outs)"
            break
        fi
    done
done < "$config"

[ "${#want[@]}" -gt 0 ] || { say "no usable assignments — nothing to do"; exit 0; }

# --- move whatever ended up on the wrong screen --------------------------
ws_json=$(i3-msg -t get_workspaces 2>/dev/null) || exit 0
focused=$(printf '%s' "$ws_json" | jq -r '.[] | select(.focused) | .name')

moved=0
while IFS=$'\t' read -r name num out; do
    target="${want["name:$name"]:-}"
    [ -n "$target" ] || target="${want["num:$num"]:-}"

    if [ -z "$target" ]; then
        say "skip    $name (not assigned to any active output)"
        continue
    fi
    if [ "$target" = "$out" ]; then
        say "ok      $name already on $out"
        continue
    fi

    say "move    $name: $out -> $target"
    [ "$dry" -eq 1 ] && continue
    i3-msg "workspace --no-auto-back-and-forth \"$name\"; move workspace to output $target" >/dev/null
    moved=1
done < <(printf '%s' "$ws_json" | jq -r '.[] | "\(.name)\t\(.num)\t\(.output)"')

# Moving a workspace drags focus with it, so go back to where we started.
if [ "$moved" -eq 1 ] && [ -n "$focused" ]; then
    i3-msg "workspace --no-auto-back-and-forth \"$focused\"" >/dev/null
fi

exit 0
