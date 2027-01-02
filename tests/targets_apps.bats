#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  unset DISPLAY
}

teardown() { teardown_fake_home; }

@test "opencode gets a dots theme and cli.json selects it" {
  "$REPO_ROOT/theme" white >/dev/null
  f="$HOME/.config/opencode/themes/dots.json"
  [ "$(jq -r .theme.background "$f")" = "#e8e6e1" ]
  [ "$(jq -r .theme.text "$f")" = "#3a3633" ]
  [ "$(jq -r '.theme | length' "$f")" -ge 49 ]
  [ "$(jq -r .theme.name "$HOME/.config/opencode/cli.json")" = "dots" ]
  [ "$(jq -r '."$schema"' "$HOME/.config/opencode/cli.json")" = "https://opencode.ai/v2/cli.json" ]
}

@test "opencode cli.json keeps its other settings" {
  mkdir -p "$HOME/.config/opencode"
  echo '{"plugins":["a"],"theme":{"name":"gruvbox","mode":"dark"}}' > "$HOME/.config/opencode/cli.json"
  "$REPO_ROOT/theme" white >/dev/null
  [ "$(jq -r '.plugins[0]' "$HOME/.config/opencode/cli.json")" = "a" ]
  [ "$(jq -r .theme.name "$HOME/.config/opencode/cli.json")" = "dots" ]
  [ "$(jq -r .theme.mode "$HOME/.config/opencode/cli.json")" = "dark" ]
}

@test "btop gets a dots theme and btop.conf selects it, keeping other settings" {
  mkdir -p "$HOME/.config/btop"
  printf 'color_theme = "Default"\nupdate_ms = 1500\n' > "$HOME/.config/btop/btop.conf"
  "$REPO_ROOT/theme" white >/dev/null
  grep -qx 'theme\[main_bg\]="#e8e6e1"' "$HOME/.config/btop/themes/dots.theme"
  grep -qx 'color_theme = "dots"' "$HOME/.config/btop/btop.conf"
  grep -qx 'update_ms = 1500' "$HOME/.config/btop/btop.conf"
  [ "$(grep -c '^color_theme' "$HOME/.config/btop/btop.conf")" -eq 1 ]
}

@test "btop.conf is created when btop has never run" {
  "$REPO_ROOT/theme" white >/dev/null
  grep -qx 'color_theme = "dots"' "$HOME/.config/btop/btop.conf"
}

@test "rmpc gets a dots theme only when it is configured, and config.ron selects it" {
  "$REPO_ROOT/theme" white >/dev/null
  [ ! -e "$HOME/.config/rmpc" ]
  mkdir -p "$HOME/.config/rmpc"
  printf '(\n    address: "127.0.0.1:6600",\n)\n' > "$HOME/.config/rmpc/config.ron"
  "$REPO_ROOT/theme" white >/dev/null
  grep -q 'background_color: "#e8e6e1",' "$HOME/.config/rmpc/themes/dots.ron"
  grep -q 'theme: Some("dots"),' "$HOME/.config/rmpc/config.ron"
  grep -q 'address: "127.0.0.1:6600"' "$HOME/.config/rmpc/config.ron"
  "$REPO_ROOT/theme" black >/dev/null
  [ "$(grep -c 'theme: Some' "$HOME/.config/rmpc/config.ron")" -eq 1 ]
}

@test "gtk 3 and 4 import the theme and keep what the user wrote" {
  mkdir -p "$HOME/.config/gtk-3.0"
  echo 'label { font-weight: bold; }' > "$HOME/.config/gtk-3.0/gtk.css"
  "$REPO_ROOT/theme" white >/dev/null
  "$REPO_ROOT/theme" black >/dev/null
  for v in 3 4; do
    css="$HOME/.config/gtk-$v.0/gtk.css"
    [ "$(grep -c '@import' "$css")" -eq 1 ]
    grep -q "$HOME/.cache/theme/gtk$v.css" "$css"
    grep -q '#181715' "$HOME/.cache/theme/gtk$v.css"
  done
  grep -q 'font-weight: bold' "$HOME/.config/gtk-3.0/gtk.css"
  grep -q '@define-color window_bg_color #181715;' "$HOME/.cache/theme/gtk4.css"
}

@test "gtk prefers dark for dark themes and light for white" {
  mkdir -p "$HOME/.config/gtk-3.0"
  printf '[Settings]\ngtk-theme-name=HighContrastInverse\ngtk-font-name=Sans 11\n' > "$HOME/.config/gtk-3.0/settings.ini"
  "$REPO_ROOT/theme" black >/dev/null
  f="$HOME/.config/gtk-3.0/settings.ini"
  grep -qx 'gtk-theme-name=Adwaita' "$f"
  grep -qx 'gtk-application-prefer-dark-theme=1' "$f"
  grep -qx 'gtk-font-name=Sans 11' "$f"
  "$REPO_ROOT/theme" white >/dev/null
  grep -qx 'gtk-application-prefer-dark-theme=0' "$f"
  [ "$(grep -c 'prefer-dark' "$f")" -eq 1 ]
  grep -qx 'gtk-application-prefer-dark-theme=0' "$HOME/.config/gtk-4.0/settings.ini"
}

@test "bash takes fzf and ls colors from the theme" {
  "$REPO_ROOT/theme" white >/dev/null
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic 'printf "%s\n%s\n%s" "$FZF_DEFAULT_OPTS" "$LS_COLORS" "$BAT_THEME"' 2>/dev/null
  [[ "$output" == *"bg:#e8e6e1"* ]]
  [[ "$output" == *"di=1;38;2;63;107;138"* ]]
  [[ "$output" == *"ansi"* ]]
  grep -qE "color=.(fg|bg|hl):#" "$REPO_ROOT/home/bashrc" && return 1; true
}

@test "qt6ct gets a dots palette and selects it with fusion, and qt5ct is left alone" {
  mkdir -p "$HOME/.config/qt6ct"
  printf '[Appearance]\nstyle=kvantum\n\n[Fonts]\nfixed="Mono,10"\n' > "$HOME/.config/qt6ct/qt6ct.conf"
  "$REPO_ROOT/theme" white >/dev/null
  d="$HOME/.config/qt6ct"
  line=$(grep '^active_colors=' "$d/colors/dots.conf")
  [ "$(tr ',' '\n' <<<"${line#*=}" | wc -l)" -eq 21 ]
  [[ "$line" == "active_colors=#ff3a3633, "* ]]
  grep -q '^disabled_colors=#ff9a948d' "$d/colors/dots.conf"
  grep -qx "color_scheme_path=$d/colors/dots.conf" "$d/qt6ct.conf"
  grep -qx 'custom_palette=true' "$d/qt6ct.conf"
  grep -qx 'style=Fusion' "$d/qt6ct.conf"
  grep -qx 'icon_theme=breeze' "$d/qt6ct.conf"
  grep -qx 'fixed="Mono,10"' "$d/qt6ct.conf"
  [ "$(grep -c '^style=' "$d/qt6ct.conf")" -eq 1 ]
  [ ! -e "$HOME/.config/qt5ct" ]
  "$REPO_ROOT/theme" black >/dev/null
  grep -qx 'icon_theme=breeze-dark' "$d/qt6ct.conf"
}

@test "the X session asks Qt to use qt6ct, before anything starts" {
  f="$REPO_ROOT/home/xinitrc"
  grep -q qt5ct "$f" && return 1
  qt_n=$(grep -n '^export QT_QPA_PLATFORMTHEME=qt6ct$' "$f" | cut -d: -f1)
  theme_n=$(grep -n '^theme ' "$f" | cut -d: -f1)
  [ -n "$qt_n" ]
  [ "$qt_n" -lt "$theme_n" ]
}

@test "gimp gets a dots theme on top of its own styles, and gimprc selects it" {
  export GIMP_DATA="$BATS_TEST_TMPDIR/gimp"
  mkdir -p "$GIMP_DATA/themes/Default" "$HOME/.config/GIMP/3.2"
  touch "$GIMP_DATA/themes/Default/common-dark.css" "$GIMP_DATA/themes/Default/common-light.css"
  printf '(config-version "3.2.6")\n(theme "Default")\n\n# end of gimprc\n' > "$HOME/.config/GIMP/3.2/gimprc"
  "$REPO_ROOT/theme" black >/dev/null
  t="$HOME/.config/GIMP/3.2/themes/dots"
  for f in gimp gimp-dark gimp-gray gimp-light; do
    grep -q '@define-color bg-color #181715;' "$t/$f.css"
    grep -qF "@import url(\"file://$GIMP_DATA/themes/Default/common-dark.css\");" "$t/$f.css"
  done
  g="$HOME/.config/GIMP/3.2/gimprc"
  grep -qx '(theme "dots")' "$g"
  grep -qx '(theme-scheme dark)' "$g"
  grep -qx '(config-version "3.2.6")' "$g"
  "$REPO_ROOT/theme" white >/dev/null
  grep -qx '(theme-scheme light)' "$g"
  grep -q 'common-light.css' "$t/gimp.css"
  [ "$(grep -c '^(theme ' "$g")" -eq 1 ]
  [ "$(grep -c '^(theme-scheme ' "$g")" -eq 1 ]
}

@test "gimp is left alone when it has never run" {
  export GIMP_DATA="$BATS_TEST_TMPDIR/gimp"
  "$REPO_ROOT/theme" black >/dev/null
  [ ! -e "$HOME/.config/GIMP" ]
}

@test "kdenlive gets a dots color scheme and kdenliverc selects it" {
  mkdir -p "$HOME/.config"
  printf '[UiSettings]\nColorScheme=KvMojave\nColorSchemePath=KvMojave.colors\n\n[misc]\nkeep=1\n' > "$HOME/.config/kdenliverc"
  "$REPO_ROOT/theme" black >/dev/null
  f="$HOME/.local/share/color-schemes/dots.colors"
  grep -qx 'BackgroundNormal=24,23,21' "$f"
  grep -qx 'Name=dots' "$f"
  for s in Window View Button Selection Tooltip Header Complementary; do grep -qx "\[Colors:$s\]" "$f"; done
  grep -qx 'ColorScheme=dots' "$HOME/.config/kdenliverc"
  grep -qx 'ColorSchemePath=dots.colors' "$HOME/.config/kdenliverc"
  grep -qx 'keep=1' "$HOME/.config/kdenliverc"
}

@test "kdenlive is left alone when it has never run" {
  "$REPO_ROOT/theme" black >/dev/null
  [ ! -e "$HOME/.config/kdenliverc" ]
  [ ! -e "$HOME/.local/share/color-schemes/dots.colors" ]
}

@test "obs gets a dots variant of yami and user.ini selects it" {
  mkdir -p "$HOME/.config/obs-studio"
  printf '[General]\nFirstRun=true\n' > "$HOME/.config/obs-studio/user.ini"
  "$REPO_ROOT/theme" black >/dev/null
  t="$HOME/.config/obs-studio/themes/Yami_dots.ovt"
  grep -q "id: 'com.obsproject.Yami.dots';" "$t"
  grep -q "extends: 'com.obsproject.Yami';" "$t"
  grep -q -- '--bg_window: #181715;' "$t"
  grep -qx 'Theme=com.obsproject.Yami.dots' "$HOME/.config/obs-studio/user.ini"
  grep -qx 'FirstRun=true' "$HOME/.config/obs-studio/user.ini"
  "$REPO_ROOT/theme" white >/dev/null
  grep -q "extends: 'com.obsproject.Yami.Light';" "$t"
  grep -q "dark: 'false';" "$t"
}

@test "obs is left alone when it has never run" {
  "$REPO_ROOT/theme" black >/dev/null
  [ ! -e "$HOME/.config/obs-studio" ]
}

@test "qt gets a readable default font once, and keeps a font the user chose" {
  mkdir -p "$HOME/.config/qt6ct"
  printf '[Fonts]\nfixed="Mono,11"\n' > "$HOME/.config/qt6ct/qt6ct.conf"
  "$REPO_ROOT/theme" black >/dev/null
  "$REPO_ROOT/theme" white >/dev/null
  grep -qx 'general="Noto Sans,10"' "$HOME/.config/qt6ct/qt6ct.conf"
  grep -qx 'fixed="Mono,11"' "$HOME/.config/qt6ct/qt6ct.conf"
  [ "$(grep -c '^general=' "$HOME/.config/qt6ct/qt6ct.conf")" -eq 1 ]
}

@test "gtk 4 popovers and tooltips draw no shadow, like gtk 3 menus" {
  "$REPO_ROOT/theme" blue >/dev/null
  f="$HOME/.cache/theme/gtk4.css"
  grep -q 'popover > contents' "$f"
  awk '/popover > contents/,/}/' "$f" | grep -q 'box-shadow: none;'
}

@test "the package lists carry qt6ct and none of qt5ct, pavucontrol, sway or the kde portal" {
  for f in pacman void all-native; do
    grep -qx qt6ct "$REPO_ROOT/packages/$f.txt"
    grep -qxE 'qt5ct|pavucontrol|sway|swaybg|xdg-desktop-portal-kde' "$REPO_ROOT/packages/$f.txt" && return 1
  done
  true
}
