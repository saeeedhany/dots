#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE"
  printf '#!/bin/sh\necho "$@"\n' > "$FAKE/glint"
  chmod +x "$FAKE/glint"
}

space() {
  printf '#!/bin/sh\necho "%s"\n' "$1" > "$FAKE/xprop"
  printf '#!/bin/sh\ncat <<X\nMonitors: 2\n 0: +*eDP 1920/344x1080/194+0+0  eDP\n 1: +HDMI-1-0 2560/600x1440/340+1920+0  HDMI-1-0\nX\n' > "$FAKE/xrandr"
  chmod +x "$FAKE/xprop" "$FAKE/xrandr"
}

@test "glint opens in the empty part of the bar" {
  space '_DWM_BAR_SPACE = 149, 0, 1273, 21'
  PATH="$FAKE:$PATH" run "$REPO_ROOT/bin/glint-bar" --count no
  [ "$output" = "--position top-left --gap 149 --offset 1 --width 1252 --border 0 --count no" ]
}

@test "on a second monitor the place is counted from that monitor" {
  space '_DWM_BAR_SPACE = 2069, 0, 1900, 21, 149, 0, 1700, 21'
  PATH="$FAKE:$PATH" run "$REPO_ROOT/bin/glint-bar"
  [[ "$output" == "--position top-left --gap 149 --offset 1 --width 1879"* ]]
}

@test "with no room in the bar glint opens where its config says" {
  for v in '_DWM_BAR_SPACE:  not found.' '_DWM_BAR_SPACE = ' '_DWM_BAR_SPACE = 149, 0, 300, 21'; do
    space "$v"
    PATH="$FAKE:$PATH" run "$REPO_ROOT/bin/glint-bar"
    [ "$status" -eq 0 ]
    [ -z "$output" ]
  done
}
