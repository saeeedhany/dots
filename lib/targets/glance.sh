#!/usr/bin/env bash

glance_hsl() {
  local h="${1#\#}"
  awk -v r=$((16#${h:0:2})) -v g=$((16#${h:2:2})) -v b=$((16#${h:4:2})) 'BEGIN {
    r /= 255; g /= 255; b /= 255
    mx = r; if (g > mx) mx = g; if (b > mx) mx = b
    mn = r; if (g < mn) mn = g; if (b < mn) mn = b
    l = (mx + mn) / 2; d = mx - mn; hue = 0; s = 0
    if (d > 0) {
      s = (l > 0.5) ? d / (2 - mx - mn) : d / (mx + mn)
      if (mx == r) hue = (g - b) / d + (g < b ? 6 : 0)
      else if (mx == g) hue = (b - r) / d + 2
      else hue = (r - g) / d + 4
      hue *= 60
    }
    printf "%d %d %d\n", int(hue + 0.5) % 360, int(s * 100 + 0.5), int(l * 100 + 0.5)
  }'
}

render_glance() {
  local light=true contrast=1.0
  if theme_dark; then light=false; contrast=1.15; fi
  mkdir -p "$CACHE"
  cat > "$CACHE/glance.yml" <<GLANCE
theme:
  light: $light
  background-color: $(glance_hsl "$bg")
  primary-color: $(glance_hsl "$accent")
  positive-color: $(glance_hsl "$green")
  negative-color: $(glance_hsl "$red")
  contrast-multiplier: $contrast
  custom-css-file: /assets/user.css
GLANCE
}

reload_glance() {
  local host="${GLANCE_HOST:-chips}" dir="${GLANCE_DIR:-services/glance}" file="$CACHE/glance.yml"
  if [[ "$(hostname)" == "$host" ]]; then
    [[ -d "$HOME/$dir" ]] && cp "$file" "$HOME/$dir/theme.yml"
    return 0
  fi
  grep -qiE "^host .*\b$host\b" "$HOME/.ssh/config" 2>/dev/null || return 0
  ssh -o BatchMode=yes -o ConnectTimeout=5 "$host" \
    "[ -d '$dir' ] || exit 0; cat > '$dir/theme.yml.tmp' && mv '$dir/theme.yml.tmp' '$dir/theme.yml'" < "$file" \
    || info "glance: $host is offline, it gets the theme next time"
}
