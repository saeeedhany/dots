#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  unset DISPLAY
  FF="$HOME/.mozilla/firefox"
  mkdir -p "$FF/abc.default-release" "$BATS_TEST_TMPDIR/elsewhere"
  cat > "$FF/profiles.ini" <<INI
[Profile1]
Name=default-release
IsRelative=1
Path=abc.default-release

[Profile0]
Name=Other
IsRelative=0
Path=$BATS_TEST_TMPDIR/elsewhere

[General]
StartWithLastProfile=1
INI
}

teardown() { teardown_fake_home; }

@test "every profile gets userChrome, userContent and the stylesheet pref" {
  "$REPO_ROOT/theme" blue >/dev/null
  for p in "$FF/abc.default-release" "$BATS_TEST_TMPDIR/elsewhere"; do
    grep -q '#13161b' "$p/chrome/userChrome.css"
    [ -f "$p/chrome/userContent.css" ]
    grep -qF 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' "$p/user.js"
  done
}

@test "user.js keeps existing lines and never duplicates the pref" {
  echo 'user_pref("a", 1);' > "$FF/abc.default-release/user.js"
  "$REPO_ROOT/theme" blue >/dev/null
  "$REPO_ROOT/theme" white >/dev/null
  grep -qF 'user_pref("a", 1);' "$FF/abc.default-release/user.js"
  [ "$(grep -c legacyUserProfileCustomizations "$FF/abc.default-release/user.js")" -eq 1 ]
}

@test "userContent only styles Firefox's own pages" {
  "$REPO_ROOT/theme" blue >/dev/null
  f="$FF/abc.default-release/chrome/userContent.css"
  # every rule must sit inside an @-moz-document block (brace depth >= 2)
  awk '
    /@-moz-document/ { doc = 1 }
    { for (i = 1; i <= length($0); i++) {
        ch = substr($0, i, 1)
        if (ch == "{") { depth++; if (depth == 1 && !doc) bad = 1 }
        if (ch == "}") { depth--; if (depth == 0) doc = 0 }
    } }
    END { exit bad }' "$f"
  grep -q 'url-prefix("about:")' "$f"
}

@test "no firefox profile yet is fine" {
  rm -rf "$HOME/.mozilla"
  run "$REPO_ROOT/theme" blue
  [ "$status" -eq 0 ]
  [[ "$output" == *"no profile yet"* ]]
}

@test "every target the theme command lists is implemented" {
  for t in wallpaper xresources dunst tmux bash zathura nvim vesktop firefox; do
    [ -f "$REPO_ROOT/lib/targets/$t.sh" ] || { echo "missing $t"; return 1; }
    grep -q "^render_$t()" "$REPO_ROOT/lib/targets/$t.sh"
    grep -q "^reload_$t()" "$REPO_ROOT/lib/targets/$t.sh"
  done
}

@test "profiles missing from profiles.ini (profile groups) are themed too" {
  mkdir -p "$FF/xyz.Profile 5"
  touch "$FF/xyz.Profile 5/prefs.js"
  "$REPO_ROOT/theme" blue >/dev/null
  grep -q '#13161b' "$FF/xyz.Profile 5/chrome/userChrome.css"
}

@test "zen profiles get the same files as firefox" {
  Z="$HOME/.config/zen"
  mkdir -p "$Z/z1.Default (release)"
  printf '[Profile0]\nName=Default (release)\nIsRelative=1\nPath=z1.Default (release)\n' > "$Z/profiles.ini"
  "$REPO_ROOT/theme" blue >/dev/null
  grep -q '#13161b' "$Z/z1.Default (release)/chrome/userChrome.css"
  grep -qF 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' "$Z/z1.Default (release)/user.js"
}

@test "userChrome overrides every color an installed Firefox theme can set, by Firefox's current names" {
  "$REPO_ROOT/theme" blue >/dev/null
  f="$FF/abc.default-release/chrome/userChrome.css"
  for v in toolbar-background-color toolbar-text-color \
           toolbar-field-background-color toolbar-field-text-color toolbar-field-border-color \
           toolbar-field-background-color-focus toolbar-field-text-color-focus toolbar-field-border-color-focus \
           lwt-toolbar-field-highlight lwt-toolbar-field-highlight-text \
           panel-background-color panel-text-color panel-border-color \
           urlbarview-background-color-selected urlbarview-text-color-selected urlbarview-background-color-hover \
           tab-background-color-selected tab-text-color-selected lwt-tab-line-color tab-icon-fill-loading \
           sidebar-background-color sidebar-text-color sidebar-border-color \
           toolbarbutton-icon-fill toolbarbutton-icon-fill-attention \
           newtab-background-color newtab-background-color-secondary newtab-text-primary-color tabpanel-background-color \
           chrome-content-separator-color toolbarseparator-color tabs-navbar-separator-color; do
    grep -qE -- "--$v: #[0-9a-f]{6} !important;" "$f" || { echo "not set: --$v"; return 1; }
  done
}

@test "the open address bar uses the theme, not an installed theme's green" {
  "$REPO_ROOT/theme" storm >/dev/null
  f="$FF/abc.default-release/chrome/userChrome.css"
  grep -qx '  --toolbar-field-background-color-focus: #272d31 !important;' "$f"
  grep -qx '  --toolbar-field-border-color-focus: #c8ad6e !important;' "$f"
  grep -qx '  --urlbarview-background-color-selected: #3e474e !important;' "$f"
}

@test "the address bar colors follow every theme" {
  source "$REPO_ROOT/lib/log.sh"; source "$REPO_ROOT/lib/theme.sh"
  f="$FF/abc.default-release/chrome/userChrome.css"
  while read -r n; do
    "$REPO_ROOT/theme" "$n" >/dev/null
    theme_load "$n"
    grep -qx "  --toolbar-field-background-color-focus: $bg3 !important;" "$f" || { echo "$n: focus bg"; return 1; }
    grep -qx "  --toolbar-field-border-color-focus: $accent !important;" "$f" || { echo "$n: focus border"; return 1; }
    grep -qx "  --panel-background-color: $bg1 !important;" "$f" || { echo "$n: panel"; return 1; }
    grep -qx "  --urlbarview-background-color-selected: $line !important;" "$f" || { echo "$n: selected row"; return 1; }
    ! grep -qiE '#(282828|689d6a)' "$f" || [ "$n" = gruvbox ] || { echo "$n: gruvbox colors left"; return 1; }
  done < <(theme_names)
}

@test "firefox popups draw no shadow and keep no room for one, so no dark box shows around them" {
  "$REPO_ROOT/theme" blue >/dev/null
  f="$FF/abc.default-release/chrome/userChrome.css"
  grep -q -- '--panel-box-shadow: none !important;' "$f"
  grep -q -- '--panel-box-shadow-margin: 0px !important;' "$f"
}

@test "firefox draws its windows with transparency, so rounded popup corners are clear, once and only once" {
  "$REPO_ROOT/theme" blue >/dev/null
  "$REPO_ROOT/theme" white >/dev/null
  f="$FF/abc.default-release/user.js"
  [ "$(grep -cxF 'user_pref("mozilla.widget.use-argb-visuals", true);' "$f")" -eq 1 ]
  [ "$(grep -c legacyUserProfileCustomizations "$f")" -eq 1 ]
}
