#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE" "$HOME/.ssh"
  printf '#!/bin/sh\nfor a; do printf "%%s\\n" "$a"; done > "%s/st"\n' "$BATS_TEST_TMPDIR" > "$FAKE/st"
  chmod +x "$FAKE/st"
  export PATH="$FAKE:$PATH"
  cat > "$HOME/.ssh/config" <<'CFG'
Host chips
	HostName 192.168.0.104
Host *.lan box1 box2
Host *
	ServerAliveInterval 30
CFG
}

teardown() { teardown_fake_home; }

pick() {
  printf '#!/bin/sh\ncat > "%s/menu"\necho "%s"\n' "$BATS_TEST_TMPDIR" "$1" > "$FAKE/dmenu"
  chmod +x "$FAKE/dmenu"
  "$REPO_ROOT/bin/remote"
}

@test "the menu lists every named host from ssh config and no patterns" {
  pick ""
  [ "$(paste -sd' ' "$BATS_TEST_TMPDIR/menu")" = "box1 box2 chips" ]
}

@test "picking a host opens st titled with it, in a tmux session that survives a dropped connection" {
  pick chips
  [ "$(sed -n 1,2p "$BATS_TEST_TMPDIR/st" | paste -sd' ')" = "-t chips" ]
  grep -qx ssh "$BATS_TEST_TMPDIR/st"
  grep -q 'tmux new -A -s main' "$BATS_TEST_TMPDIR/st"
}

@test "a host given on the command line skips the menu" {
  "$REPO_ROOT/bin/remote" box1
  [ ! -e "$BATS_TEST_TMPDIR/menu" ]
  grep -qx box1 "$BATS_TEST_TMPDIR/st"
}

@test "escaping the menu opens nothing" {
  pick ""
  [ ! -e "$BATS_TEST_TMPDIR/st" ]
}

@test "super r opens the host menu" {
  grep -A1 -x 'super + r' "$REPO_ROOT/config/sxhkd/sxhkdrc" | tail -1 | grep -qx '    remote'
}
