#!/usr/bin/env bash
# Colors for dwm, st and dmenu, which read them from the X resource database.
# shellcheck disable=SC2154 # theme variables are set by theme_load

# binary_supports <path> <marker>: true if the binary was built with the
# xresources patch.
binary_supports() { [[ -f "$1" ]] && grep -qa "$2" "$1"; }

# signal_patched <name> <marker> <signal>: signal each running <name> whose
# own binary carries the patch marker. Checks /proc/<pid>/exe, not the file
# on disk: after a reinstall the running process is still the old build, and
# an unpatched dwm dies on SIGHUP (ending the X session), st on SIGUSR1.
# Prints the pids it signalled.
signal_patched() {
  local name="$1" marker="$2" sig="$3" pid
  for pid in $(pgrep -x "$name"); do
    if grep -qa "$marker" "/proc/$pid/exe" 2>/dev/null; then
      kill "-$sig" "$pid" && printf '%s\n' "$pid"
    else
      info "$name ($pid): built before the xresources patch, log out and back in to recolor it" >&2
    fi
  done
}

tint() {
  local a="${1#\#}" b="${2#\#}" i out="#"
  for i in 0 2 4; do
    out+="$(printf '%02x' $(( (16#${a:i:2} * 3 + 16#${b:i:2}) / 4 )))"
  done
  printf '%s' "$out"
}

render_xresources() {
  local i c
  {
    printf 'dwm.normbgcolor: %s\n' "$bg"
    printf 'dwm.selbgcolor: %s\n' "$bg"
    printf 'dwm.normbordercolor: %s\n' "$line"
    printf 'dwm.selbordercolor: %s\n' "$line2"
    printf 'dwm.normfgcolor: %s\n' "$fg1"
    printf 'dwm.selfgcolor: %s\n' "$fg"
    printf 'dwm.accentcolor: %s\n' "$accent"
    printf 'dwm.redcolor: %s\n' "$red"
    printf 'dwm.dimcolor: %s\n' "$fg3"
    printf 'st.background: %s\n' "$bg"
    printf 'st.foreground: %s\n' "$fg"
    printf 'st.cursorColor: %s\n' "$cursor"
    for i in $(seq 0 15); do
      c="color$i"
      printf 'st.color%d: %s\n' "$i" "${!c}"
    done
    printf 'dmenu.background: %s\n' "$bg"
    printf 'dmenu.foreground: %s\n' "$fg1"
    printf 'dmenu.selbackground: %s\n' "$bg"
    printf 'dmenu.selforeground: %s\n' "$fg"
    printf 'dmenu.bordercolor: %s\n' "$line2"
    printf 'slock.init: %s\n' "$bg"
    printf 'slock.input: %s\n' "$line"
    printf 'slock.failed: %s\n' "$red_dark"
    printf 'note.background: %s\n' "$bg3"
    printf 'note.color1: %s\n' "$(tint "$bg3" "$accent")"
    printf 'note.color2: %s\n' "$(tint "$bg3" "$green")"
    printf 'note.color3: %s\n' "$(tint "$bg3" "$blue")"
    printf 'note.color4: %s\n' "$(tint "$bg3" "$red")"
    printf 'note.foreground: %s\n' "$fg"
    printf 'note.cursor: %s\n' "$cursor"
    printf 'pock.background: %s\n' "$bg"
    printf 'pock.foreground: %s\n' "$fg"
    printf 'pock.dim: %s\n' "$fg1"
    printf 'pock.accent: %s\n' "$accent"
    printf 'pock.border: %s\n' "$line2"
  } > "$HOME/.cache/theme/Xresources"
}

reload_xresources() {
  [[ "${THEME_X:-0}" == 1 ]] || return 0
  xrdb -merge "$HOME/.cache/theme/Xresources"
  if [[ -n "$(signal_patched dwm normbgcolor HUP)" ]]; then
    # dwm acts on SIGHUP at its next X event: touch a root property to send one
    xprop -root -f _DOTS_WAKE 8s -set _DOTS_WAKE "$(date +%s%N)"
  fi
  signal_patched st cursorColor USR1 >/dev/null
  signal_patched note note.background USR1 >/dev/null
  if command -v pock >/dev/null && pgrep -x pock >/dev/null; then
    pock reload >/dev/null 2>&1 || true
  fi
}
