#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  ONYX="$HOME/.config/vesktop/themes/onyx.theme.css"
  setup_fake_home
  unset DISPLAY
}

teardown() { teardown_fake_home; }

@test "grey reproduces today's onyx.theme.css with grey's warm tint" {
  [ -f "$ONYX" ] || skip "no onyx.theme.css on this machine"
  "$REPO_ROOT/theme" grey >/dev/null
  diff <(grep -v '@name' "$HOME/.config/vesktop/themes/grey.theme.css" | tr A-F a-f) \
       <(grep -v '@name' "$ONYX" | tr A-F a-f | sed 's/#282828/#2a2826/g; s/#2c2c2c/#2e2c2a/g; s/#303030/#32302e/g; s/#353535/#373533/g; s/#4e4e4e/#514f4b/g; s/#5a5a5a/#5e5b56/g; s/#7a7373/#7c7771/g; s/#666666/#6a6662/g; s/#c26a6a/#c2716a/g; s/#a85454/#a85b54/g; s/#c77a7a/#c7807a/g; s/#d27c7c/#d2837c/g; s/rgba(40, 40, 40,/rgba(42, 40, 38,/g; s/rgba(44, 44, 44,/rgba(46, 44, 42,/g; s/rgba(48, 48, 48,/rgba(50, 48, 46,/g; s/rgba(53, 53, 53,/rgba(55, 53, 51,/g; s/rgba(78, 78, 78,/rgba(81, 79, 75,/g; s/rgba(90, 90, 90,/rgba(94, 91, 86,/g; s/rgba(122, 115, 115,/rgba(124, 119, 113,/g; s/rgba(102, 102, 102,/rgba(106, 102, 98,/g; s/rgba(194, 106, 106,/rgba(194, 113, 106,/g; s/rgba(168, 84, 84,/rgba(168, 91, 84,/g; s/rgba(199, 122, 122,/rgba(199, 128, 122,/g; s/rgba(210, 124, 124,/rgba(210, 131, 124,/g')
}

@test "the template holds no literal colors except black shadows" {
  t="$REPO_ROOT/templates/vesktop.css"
  [ -f "$t" ]
  grep -qE '#[0-9a-fA-F]{6}\b' "$t" && return 1
  others=$(grep -oE 'rgba?\([0-9]+, *[0-9]+, *[0-9]+' "$t" | grep -v 'rgba(0, 0, 0' || true)
  [ -z "$others" ]
}

@test "gruvbox renders gruvbox colors with nothing left unfilled" {
  "$REPO_ROOT/theme" gruvbox >/dev/null
  f="$HOME/.config/vesktop/themes/gruvbox.theme.css"
  grep -q '#1d2021' "$f"
  grep -q '#83a598' "$f"
  grep -q '{{' "$f" && return 1
  grep -q '@name gruvbox' "$f"
}

@test "settings.json points at the new theme and keeps other settings" {
  mkdir -p "$HOME/.config/vesktop/settings"
  printf '{"enabledThemes":["onyx.theme.css"],"other":1}' > "$HOME/.config/vesktop/settings/settings.json"
  "$REPO_ROOT/theme" blue >/dev/null
  [ "$(jq -c .enabledThemes "$HOME/.config/vesktop/settings/settings.json")" = '["blue.theme.css"]' ]
  [ "$(jq .other "$HOME/.config/vesktop/settings/settings.json")" = 1 ]
}

@test "no settings.json is fine" {
  run "$REPO_ROOT/theme" blue
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/vesktop/themes/blue.theme.css" ]
}

@test "theme_fill fails on an unknown placeholder" {
  source "$REPO_ROOT/lib/log.sh"; source "$REPO_ROOT/lib/theme.sh"
  theme_load grey
  printf 'a {{nope}} b\n' > "$BATS_TEST_TMPDIR/t"
  run theme_fill "$BATS_TEST_TMPDIR/t" "$BATS_TEST_TMPDIR/out"
  [ "$status" -eq 1 ]
}

alone() {
  command -v bwrap >/dev/null || skip "bubblewrap not installed"
  bwrap --dev-bind / / --unshare-pid --proc /proc bash -c '
    source "$1/lib/log.sh"; source "$1/lib/targets/vesktop.sh"
    "${@:2}" & p=$!
    sleep 0.2
    reload_vesktop
    kill "$p"' _ "$REPO_ROOT" "$@"
}

@test "a command line that merely mentions vesktop is not Vesktop running" {
  run alone bash -c 'sleep 5 # vesktop/themes'
  [ "$status" -eq 0 ]
  [[ "$output" != *"Ctrl+R"* ]]
}

@test "a running Vesktop gets the Ctrl+R hint" {
  cp "$(command -v sleep)" "$BATS_TEST_TMPDIR/vesktop"
  run alone "$BATS_TEST_TMPDIR/vesktop" 5
  [ "$status" -eq 0 ]
  [[ "$output" == *"Ctrl+R"* ]]
}

@test "theme_fill follows a theme switch inside one run" {
  source "$REPO_ROOT/lib/log.sh"; source "$REPO_ROOT/lib/theme.sh"
  printf '{{name}} {{accent}} {{accent_rgb}}\n' > "$BATS_TEST_TMPDIR/t"
  theme_load blue
  theme_fill "$BATS_TEST_TMPDIR/t" "$BATS_TEST_TMPDIR/a"
  theme_load white
  theme_fill "$BATS_TEST_TMPDIR/t" "$BATS_TEST_TMPDIR/b"
  [ "$(cat "$BATS_TEST_TMPDIR/a")" = "blue $(sed -n 's/^accent=//p' "$REPO_ROOT/themes/blue") $(hex_rgb "$(sed -n 's/^accent=//p' "$REPO_ROOT/themes/blue")")" ]
  [ "$(cat "$BATS_TEST_TMPDIR/b")" = "white $(sed -n 's/^accent=//p' "$REPO_ROOT/themes/white") $(hex_rgb "$(sed -n 's/^accent=//p' "$REPO_ROOT/themes/white")")" ]
}
