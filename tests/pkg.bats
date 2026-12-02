#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  DRY_RUN=0
  source "$REPO_ROOT/lib/log.sh"
  source "$REPO_ROOT/lib/pkg.sh"
}

@test "pkg_list strips comments and blank lines" {
  printf '# header\n\nfoo   # trailing\n  bar\n\n' > "$BATS_TEST_TMPDIR/list"
  run pkg_list "$BATS_TEST_TMPDIR/list"
  [ "$status" -eq 0 ]
  [ "$output" = $'foo\nbar' ]
}

@test "every curated native package exists in the repos" {
  while read -r p; do
    pacman -Si "$p" >/dev/null 2>&1 || { echo "not in repos: $p"; return 1; }
  done < <(pkg_list "$REPO_ROOT/packages/pacman.txt")
}

@test "every binary the configs call is on PATH" {
  for b in picom dunst sxhkd feh scrot xdotool xclip xcolor brightnessctl pamixer \
           notify-send acpi sensors tmux nvim fzf bat rg fd tree nnn zathura \
           setxkbmap xrandr xset xsetroot xkill jq magick xrdb xprop dunstctl; do
    command -v "$b" >/dev/null || { echo "not on PATH: $b"; return 1; }
  done
}

@test "every curated void package exists in the void repos" {
  command -v xbps-query >/dev/null || skip "not on void"
  while read -r p; do
    xbps-query -R "$p" >/dev/null 2>&1 || { echo "not in repos: $p"; return 1; }
  done < <(pkg_list "$REPO_ROOT/packages/void.txt")
}

@test "pkg_distro names the distro by its package manager" {
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE"
  printf '#!/bin/sh\n' > "$FAKE/xbps-install"
  chmod +x "$FAKE/xbps-install"
  [ "$(PATH="$FAKE:$PATH" pkg_distro)" = void ]
  rm "$FAKE/xbps-install"
  printf '#!/bin/sh\n' > "$FAKE/pacman"
  chmod +x "$FAKE/pacman"
  [ "$(PATH="$FAKE" pkg_distro)" = arch ]
  [ -z "$(PATH="$BATS_TEST_TMPDIR/none" pkg_distro)" ]
}

@test "void installs from void.txt with xbps, arch from pacman.txt with pacman" {
  [ "$(DOTS_DISTRO=void pkg_curated_list)" = "$REPO_ROOT/packages/void.txt" ]
  [ "$(DOTS_DISTRO=arch pkg_curated_list)" = "$REPO_ROOT/packages/pacman.txt" ]
  printf 'foo\n' > "$BATS_TEST_TMPDIR/list"
  DOTS_DISTRO=void DRY_RUN=1 run pkg_install_native "$BATS_TEST_TMPDIR/list"
  [[ "$output" == *"xbps-install -S foo"* ]]
}

@test "void skips packages already installed, since xbps errors on them" {
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE"
  printf '#!/bin/sh\n[ "$1" = git ]\n' > "$FAKE/xbps-query"
  chmod +x "$FAKE/xbps-query"
  printf 'git\nfoo\n' > "$BATS_TEST_TMPDIR/list"
  PATH="$FAKE:$PATH" DOTS_DISTRO=void DRY_RUN=1 run pkg_install_native "$BATS_TEST_TMPDIR/list"
  [[ "$output" == *"xbps-install -S foo"* ]]
  [[ "$output" != *"git"* ]]
  printf 'git\n' > "$BATS_TEST_TMPDIR/list"
  PATH="$FAKE:$PATH" DOTS_DISTRO=void DRY_RUN=1 run pkg_install_native "$BATS_TEST_TMPDIR/list"
  [ -z "$output" ]
}

@test "every command the configs call has a void package" {
  for p in picom dunst sxhkd feh scrot xdotool xclip xcolor brightnessctl pamixer libnotify acpi \
           lm_sensors tmux neovim fzf bat ripgrep fd tree nnn zathura setxkbmap xrandr xset \
           xsetroot xkill jq ImageMagick xrdb xprop xinput xss-lock clipnotify imv pulseaudio-utils \
           dbus elogind pipewire wireplumber ncurses; do
    grep -qx "$p" "$REPO_ROOT/packages/void.txt" || { echo "missing from void.txt: $p"; return 1; }
  done
}

@test "void enables dbus and elogind and lets pipewire start wireplumber and pulse" {
  DRY_RUN=1 run pkg_void_services
  [ "$status" -eq 0 ]
  [[ "$output" == *"pipewire starts wireplumber"* ]]
  [[ "$output" == *"pipewire starts pipewire"* ]]
  grep -qx polkit "$REPO_ROOT/packages/void.txt"
  grep -q 'dbus elogind polkitd' "$REPO_ROOT/lib/pkg.sh"
  grep -q 'sudo sv reload dbus' "$REPO_ROOT/lib/pkg.sh"
}

@test "void fetches marksman and the npm language servers into ~/.local" {
  DRY_RUN=1 run pkg_void_extras
  [ "$status" -eq 0 ]
  [[ "$output" == *"npm language servers"* ]]
}

@test "DRY_RUN installs nothing and names the packages" {
  printf 'foo\nbar\n' > "$BATS_TEST_TMPDIR/list"
  DRY_RUN=1 run pkg_install_native "$BATS_TEST_TMPDIR/list"
  [ "$status" -eq 0 ]
  [[ "$output" == *"foo bar"* ]]
}
