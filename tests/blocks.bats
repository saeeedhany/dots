#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  P="$BATS_TEST_TMPDIR/proc"
  mkdir -p "$P/100/fd" "$P/200/fd"
  echo bash > "$P/100/comm"
  printf 'bash\0' > "$P/100/cmdline"
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE" "$HOME/.ssh"
  printf 'Host chips\n\tHostName 192.168.0.104\n' > "$HOME/.ssh/config"
  printf '#!/bin/sh\necho potato\n' > "$FAKE/hostname"
  chmod +x "$FAKE/hostname"
  export PATH="$FAKE:$PATH" SERVER_SYNC=1
}

teardown() { teardown_fake_home; }

rec() { RECORD_PROC="$P" "$REPO_ROOT/config/dwmblocks/scripts/recording"; }
srv() { "$REPO_ROOT/config/dwmblocks/scripts/server" "$@"; }

@test "nothing is recording: the block is empty, so the bar hides it" {
  [ -z "$(rec)" ]
}

@test "obs writing a video file shows rec, obs merely open does not" {
  echo obs > "$P/200/comm"
  ln -s /dev/null "$P/200/fd/3"
  [ -z "$(rec)" ]
  ln -s "$HOME/videos/2026-12-02 00-30-00.mkv" "$P/200/fd/4"
  [ "$(rec)" = "● rec" ]
}

@test "ffmpeg grabbing the screen shows rec, ffmpeg converting a file does not" {
  echo ffmpeg > "$P/200/comm"
  printf 'ffmpeg\0-i\0in.mp4\0out.webm\0' > "$P/200/cmdline"
  [ -z "$(rec)" ]
  printf 'ffmpeg\0-f\0x11grab\0-i\0:0\0out.mkv\0' > "$P/200/cmdline"
  [ "$(rec)" = "● rec" ]
}

@test "a dedicated screen recorder running shows rec" {
  echo simplescreenrec > "$P/200/comm"
  [ "$(rec)" = "● rec" ]
}

@test "the server block shows chips up with its temperature" {
  printf '#!/bin/sh\necho 41000\n' > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  [ "$(srv)" = "chips up 41°C" ]
}

@test "an unreachable server shows down" {
  printf '#!/bin/sh\nexit 255\n' > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  [ "$(srv)" = "chips down" ]
}

@test "the server block adds the backup age, and marks it after two days" {
  printf '#!/bin/sh\necho 41000\n' > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  mkdir -p "$HOME/.cache/backup"
  echo $(( $(date +%s) - 3 * 3600 )) > "$HOME/.cache/backup/last"
  [ "$(srv)" = "chips up 41°C, bak 3h" ]
  echo $(( $(date +%s) - 3 * 86400 )) > "$HOME/.cache/backup/last"
  [ "$(srv)" = "chips up 41°C, bak 3d!" ]
}

@test "on the server itself, or without that host in ssh config, the block hides" {
  printf '#!/bin/sh\necho chips\n' > "$FAKE/hostname"
  [ -z "$(srv)" ]
  printf '#!/bin/sh\necho potato\n' > "$FAKE/hostname"
  [ -z "$(srv other)" ]
}

@test "by default the check runs in the background so a dead server never stalls the bar" {
  printf '#!/bin/sh\nsleep 3\necho 41000\n' > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  unset SERVER_SYNC
  start=$(date +%s)
  srv >/dev/null
  [ $(( $(date +%s) - start )) -lt 2 ]
}
