#!/usr/bin/env bash
# Flat wallpaper in the theme's bg, kept in ~/pictures/wallpapers/<theme>.png,
# or the theme's own picture when the repo has wallpapers/<theme>.jpg
# shellcheck disable=SC2154 # theme variables are set by theme_load

wallpaper_picture() { printf '%s/wallpapers/%s.jpg' "$REPO_ROOT" "$THEME"; }

wallpaper_path() {
  if [[ -f "$(wallpaper_picture)" ]]; then
    printf '%s/pictures/wallpapers/%s.jpg' "$HOME" "$THEME"
  else
    printf '%s/pictures/wallpapers/%s.png' "$HOME" "$THEME"
  fi
}

render_wallpaper() {
  local out have pic
  out="$(wallpaper_path)"
  pic="$(wallpaper_picture)"
  mkdir -p "$(dirname "$out")"
  if [[ -f "$pic" ]]; then
    cmp -s "$pic" "$out" || cp "$pic" "$out"
    return 0
  fi
  if [[ -f "$out" ]]; then
    have="#$(magick "$out" -format '%[hex:p{0,0}]' info: 2>/dev/null | tr 'A-F' 'a-f' | cut -c1-6)"
    [[ "$have" == "$bg" ]] && return 0
  fi
  magick -size 1920x1080 "xc:$bg" "PNG24:$out"
}

reload_wallpaper() {
  [[ "${THEME_X:-0}" == 1 ]] || return 0
  feh --bg-fill "$(wallpaper_path)"
}
