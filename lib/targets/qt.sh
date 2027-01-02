#!/usr/bin/env bash

qt_argb() {
  local c out=()
  for c in "$@"; do out+=("#ff${c#\#}"); done
  local IFS=,
  printf '%s' "${out[*]}" | sed 's/,/, /g'
}

render_qt() {
  local d="$HOME/.config/qt6ct" icons=breeze active disabled
  theme_dark && icons=breeze-dark
  active="$(qt_argb "$fg" "$bg2" "$line2" "$line" "$bg" "$line" "$fg" "$fg" "$fg" "$bg" "$bg" "$bg" \
    "$accent" "$bg" "$blue" "$color5" "$bg1" "$bg" "$bg1" "$fg" "$fg3")"
  disabled="$(qt_argb "$fg3" "$bg2" "$line2" "$line" "$bg" "$line" "$fg3" "$fg3" "$fg3" "$bg" "$bg" "$bg" \
    "$line" "$fg3" "$fg3" "$fg3" "$bg1" "$bg" "$bg1" "$fg3" "$fg3")"
  mkdir -p "$d/colors"
  printf '[ColorScheme]\nactive_colors=%s\ndisabled_colors=%s\ninactive_colors=%s\n' \
    "$active" "$disabled" "$active" > "$d/colors/dots.conf"
  ini_set "$d/qt6ct.conf" Appearance color_scheme_path "$d/colors/dots.conf"
  ini_set "$d/qt6ct.conf" Appearance custom_palette true
  ini_set "$d/qt6ct.conf" Appearance style Fusion
  ini_set "$d/qt6ct.conf" Appearance icon_theme "$icons"
  grep -q '^general=' "$d/qt6ct.conf" || ini_set "$d/qt6ct.conf" Fonts general '"Noto Sans,10"'
  grep -q '^fixed=' "$d/qt6ct.conf" || ini_set "$d/qt6ct.conf" Fonts fixed '"monospace,10"'
}

reload_qt() {
  [[ "${QT_QPA_PLATFORMTHEME:-}" == qt6ct ]] && return 0
  info "qt: log in again once so Qt apps use qt6ct"
}
