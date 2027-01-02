#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  CONF="$REPO_ROOT/config/picom/picom.conf"
}

@test "picom moves both edges of a resized window, so the line between two windows slides" {
  grep -A1 '^animations' "$CONF" | grep -q 'triggers = \[ "geometry" \]'
  grep -q 'start = "window-x-before";' "$CONF"
  grep -q 'start = "window-x-before + window-width-before";' "$CONF"
  grep -q 'crop-x = "var-l";' "$CONF"
  grep -q 'crop-width = "var-w";' "$CONF"
}

@test "a resized window is never blended with its old picture, so it does not smear" {
  ! grep -qE 'geometry-change|saved-image-blend' "$CONF"
}

@test "a growing window is revealed, never stretched: it only scales when it shrinks" {
  grep -q 'var-sx = "(1 + var-w / window-width + ((1 - var-w / window-width) ^ 2) ^ 0.5) / 2";' "$CONF"
}

@test "picom redraws the whole screen, since partial redraws leave old strips behind a cropped window" {
  grep -q '^use-damage = false;' "$CONF"
}

@test "picom keeps opening and closing windows on the plain fade" {
  ! grep -qE '"(open|close)"' "$CONF"
  grep -q '^fading = true' "$CONF"
}

@test "switching tags is instant: show and hide get a script with no timing" {
  block=$(awk '/triggers = \[ "show", "hide" \];/ { on = 1 } on { print } on && /^}/ { exit }' "$CONF")
  [ -n "$block" ]
  [[ "$block" != *duration* ]]
}

@test "the layout slide is short" {
  d=$(sed -n 's/.*duration = \([0-9.]*\);/\1/p' "$CONF")
  [ -n "$d" ]
  for x in $d; do awk -v d="$x" 'BEGIN { exit !(d > 0 && d <= 0.2) }'; done
}

@test "the picom config parses" {
  command -v picom >/dev/null || skip "picom not installed"
  [ -n "${DISPLAY:-}" ] || skip "no display"
  run picom --config "$CONF" --diagnostics
  [ "$status" -eq 0 ]
  [[ "$output" != *ERROR* ]]
}
