#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  export HEALTH_SYS="$BATS_TEST_TMPDIR/sys" HEALTH_PROC="$BATS_TEST_TMPDIR/proc"
  mkdir -p "$HEALTH_PROC" "$HEALTH_SYS/class/thermal/thermal_zone0" "$HEALTH_SYS/class/thermal/thermal_zone1"
  printf '93784.21 1000.00\n' > "$HEALTH_PROC/uptime"
  printf '0.12 0.10 0.05 1/200 999\n' > "$HEALTH_PROC/loadavg"
  printf 'MemTotal:        3880000 kB\nMemFree:  100 kB\nMemAvailable:    3400000 kB\n' > "$HEALTH_PROC/meminfo"
  echo 41000 > "$HEALTH_SYS/class/thermal/thermal_zone0/temp"
  echo 52000 > "$HEALTH_SYS/class/thermal/thermal_zone1/temp"
  export HEALTH_PKGCACHE="$BATS_TEST_TMPDIR/pkgcache"
  mkdir -p "$HEALTH_PKGCACHE"
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE"
  for c in systemctl pacman checkupdates journalctl docker; do fake "$c" ''; done
  export PATH="$FAKE:$PATH"
}

# fake <command> <output>: a stand in that prints output (with \n as newlines) and succeeds
fake() {
  printf '%b' "$2" > "$FAKE/$1.out"
  printf '#!/bin/sh\ncat "%s"\n' "$FAKE/$1.out" > "$FAKE/$1"
  chmod +x "$FAKE/$1"
}

teardown() { teardown_fake_home; }

@test "health shows uptime, load, memory, disk and the hottest sensor" {
  run "$REPO_ROOT/bin/health"
  [ "$status" -eq 0 ]
  [[ "${lines[0]}" == *"up 1d 2h 3m, load 0.12 0.10 0.05" ]]
  [ "${lines[1]}" = "memory   469M used of 3.7G" ]
  [[ "${lines[2]}" == disk* ]]
  [ "${lines[3]}" = "temp     52°C" ]
}

@test "a machine without a battery shows no battery line, one with it does" {
  run "$REPO_ROOT/bin/health"
  [[ "$output" != *battery* ]]
  mkdir -p "$HEALTH_SYS/class/power_supply/BAT0"
  echo 87 > "$HEALTH_SYS/class/power_supply/BAT0/capacity"
  echo Charging > "$HEALTH_SYS/class/power_supply/BAT0/status"
  run "$REPO_ROOT/bin/health"
  [[ "$output" == *"battery  87% charging"* ]]
}

@test "health host runs health on that host over ssh" {
  printf '#!/bin/sh\necho "ssh $*"\n' > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  run "$REPO_ROOT/bin/health" chips
  [ "$output" = 'ssh chips $HOME/.local/bin/health' ]
}

@test "a healthy machine ends with checks ok, and health -w prints nothing" {
  run "$REPO_ROOT/bin/health"
  [ "${lines[-1]}" = "checks   ok" ]
  run "$REPO_ROOT/bin/health" -w
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "failed services are named, system and user alike" {
  printf '#!/bin/sh\ncase "$*" in *--user*) echo "pipewire.service loaded failed failed" ;; *) echo "cups.service loaded failed failed" ;; esac\n' > "$FAKE/systemctl"
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"failed: cups.service pipewire.service"* ]]
}

@test "a package cache over 10G is flagged with the command that cleans it" {
  truncate -s 11G "$HEALTH_PKGCACHE/big.pkg.tar.zst"
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"package cache 11G: sudo paccache -rk2"* ]]
}

@test "a small package cache is not flagged" {
  printf x > "$HEALTH_PKGCACHE/small.pkg.tar.zst"
  run "$REPO_ROOT/bin/health" -w
  [ -z "$output" ]
}

@test "unused packages are counted" {
  fake pacman 'bochs-debug\nelectron40\nmeson\n'
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"3 unused packages: pacman -Qdt"* ]]
}

@test "dead links in home, ~/.config and ~/.local/bin are listed, live ones are not" {
  mkdir -p "$HOME/.config" "$HOME/.local/bin"
  ln -s /nowhere/a "$HOME/.local/bin/clip.bak.1"
  ln -s /nowhere/b "$HOME/.config/picom.bak.1"
  ln -s /nowhere/c "$HOME/.bashrc.bak.1"
  ln -s /etc/hostname "$HOME/.local/bin/alive"
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"3 dead links:"* ]]
  [[ "$output" == *".local/bin/clip.bak.1"* ]]
  [[ "$output" != *alive* ]]
}

@test "a kernel error repeated this boot is flagged with its message" {
  fake journalctl "$(for i in $(seq 25); do printf 'usb 6-1: device descriptor read/64, error -71\\n'; done)boot noise\\n"
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"26 kernel errors this boot, most: usb 6-1: device descriptor read/64, error -71 (25x)"* ]]
}

@test "a few kernel errors are not flagged" {
  fake journalctl 'one\ntwo\n'
  run "$REPO_ROOT/bin/health" -w
  [ -z "$output" ]
}

@test "more than 100 pending updates are flagged, fewer are not" {
  fake checkupdates "$(for i in $(seq 146); do printf 'pkg%d 1 -> 2\\n' "$i"; done)"
  run "$REPO_ROOT/bin/health" -w
  [[ "$output" == *"146 updates: sudo pacman -Syu"* ]]
  fake checkupdates 'a 1 -> 2\n'
  run "$REPO_ROOT/bin/health" -w
  [ -z "$output" ]
}

@test "a machine without pacman, systemd or journald skips those checks" {
  T="$BATS_TEST_TMPDIR/tools"
  mkdir -p "$T"
  for c in sh awk cut df cat sort uniq head tail find hostname wc tr du date grep sed xargs basename; do
    ln -s "$(command -v "$c")" "$T/$c"
  done
  truncate -s 11G "$HEALTH_PKGCACHE/big.pkg.tar.zst"
  PATH="$T" run "$T/sh" "$REPO_ROOT/bin/health" -w
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "the full report lists every warning after the usual lines" {
  fake pacman 'meson\n'
  run "$REPO_ROOT/bin/health"
  [ "${lines[-1]}" = "warn     1 unused packages: pacman -Qdt" ]
}

@test "the bar shows a red count of warnings, and nothing when all is well" {
  S="$REPO_ROOT/config/dwmblocks/scripts/health"
  export XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache" HEALTH_SYNC=1 HEALTH_BIN="$REPO_ROOT/bin/health"
  run "$S"
  [ -z "$output" ]
  fake pacman 'meson\n'
  fake checkupdates "$(for i in $(seq 146); do printf 'p%d\\n' "$i"; done)"
  run "$S"
  [ "$output" = $'\003[! 2]\001' ]
}

@test "the health block is in the bar, checked every ten minutes and on signal 12" {
  grep -qF '{"", "~/.config/dwmblocks/scripts/health",	600,	12},' "$REPO_ROOT/../suckless/dwmblocks/blocks.def.h"
}

@test "the bar refreshes in the background only when its last result is old, then pings the bar" {
  S="$REPO_ROOT/config/dwmblocks/scripts/health"
  export XDG_CACHE_HOME="$BATS_TEST_TMPDIR/cache" HEALTH_BIN="$FAKE/slowhealth"
  printf '#!/bin/sh\necho call >> "%s"\nsleep 0.3\necho warning\n' "$BATS_TEST_TMPDIR/calls" > "$FAKE/slowhealth"
  printf '#!/bin/sh\necho "pkill $*" >> "%s"\n' "$BATS_TEST_TMPDIR/calls" > "$FAKE/pkill"
  chmod +x "$FAKE/slowhealth" "$FAKE/pkill"
  run "$S"
  [ -z "$output" ]
  sleep 1
  run "$S"
  [ "$output" = $'\003[! 1]\001' ]
  [ "$(cat "$BATS_TEST_TMPDIR/calls")" = "$(printf 'call\npkill -RTMIN+12 dwmblocks')" ]
  touch -d '10 minutes ago' "$XDG_CACHE_HOME/health.warnings"
  run "$S"
  sleep 1
  [ "$(grep -c call "$BATS_TEST_TMPDIR/calls")" = 2 ]
}
