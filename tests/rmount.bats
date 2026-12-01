#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$FAKE"
  for c in sshfs fusermount3; do
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls"\n' "$c" "$BATS_TEST_TMPDIR" > "$FAKE/$c"
  done
  printf '#!/bin/sh\n[ -e "%s/mounted" ]\n' "$BATS_TEST_TMPDIR" > "$FAKE/mountpoint"
  chmod +x "$FAKE"/*
  export PATH="$FAKE:$PATH"
}

teardown() { teardown_fake_home; }

@test "rmount host mounts its home at ~/remote/host and reconnects after a drop" {
  run "$REPO_ROOT/bin/rmount" chips
  [ "$status" -eq 0 ]
  [ -d "$HOME/remote/chips" ]
  grep -q "^sshfs chips: $HOME/remote/chips -o reconnect," "$BATS_TEST_TMPDIR/calls"
}

@test "a host already mounted is left alone" {
  touch "$BATS_TEST_TMPDIR/mounted"
  run "$REPO_ROOT/bin/rmount" chips
  [ "$status" -eq 0 ]
  [[ "$output" == *"already"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/calls" ]
}

@test "a failed mount leaves no empty folder behind" {
  printf '#!/bin/sh\nexit 1\n' > "$FAKE/sshfs"
  run "$REPO_ROOT/bin/rmount" chips
  [ "$status" -eq 1 ]
  [ ! -e "$HOME/remote/chips" ]
}

@test "rmount -u unmounts and removes the folder" {
  mkdir -p "$HOME/remote/chips"
  touch "$BATS_TEST_TMPDIR/mounted"
  run "$REPO_ROOT/bin/rmount" -u chips
  [ "$status" -eq 0 ]
  grep -qx "fusermount3 -u $HOME/remote/chips" "$BATS_TEST_TMPDIR/calls"
  [ ! -e "$HOME/remote/chips" ]
}

@test "rmount -u on a host that is not mounted says so" {
  run "$REPO_ROOT/bin/rmount" -u chips
  [ "$status" -eq 1 ]
  [[ "$output" == *"not mounted"* ]]
}

@test "sshfs is in both package lists" {
  grep -qx sshfs "$REPO_ROOT/packages/pacman.txt"
  grep -qx fuse-sshfs "$REPO_ROOT/packages/void.txt"
}
