#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  REMOTE="$BATS_TEST_TMPDIR/remote-home"
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$REMOTE" "$FAKE"
  printf '#!/bin/sh\nshift\ncd "%s" && exec sh -c "$*"\n' "$REMOTE" > "$FAKE/ssh"
  chmod +x "$FAKE/ssh"
  export PATH="$FAKE:$PATH" GIT_SSH_COMMAND="$FAKE/ssh"
  git config --global user.name t
  git config --global user.email t@t
  git config --global init.defaultBranch main
  git init -q "$BATS_TEST_TMPDIR/proj"
  cd "$BATS_TEST_TMPDIR/proj"
  echo a > a && git add a && git commit -qm a
  git branch side
}

teardown() { teardown_fake_home; }

@test "git server host makes a bare repo there, adds the remote and pushes every branch" {
  run "$REPO_ROOT/bin/git-server" chips
  [ "$status" -eq 0 ]
  [ "$(git remote get-url chips)" = "chips:git/proj.git" ]
  [ "$(git --git-dir="$REMOTE/git/proj.git" rev-parse main)" = "$(git rev-parse main)" ]
  git --git-dir="$REMOTE/git/proj.git" rev-parse --verify -q side >/dev/null
}

@test "running it again keeps the remote and pushes new work" {
  "$REPO_ROOT/bin/git-server" chips
  echo b > b && git add b && git commit -qm b
  run "$REPO_ROOT/bin/git-server" chips
  [ "$status" -eq 0 ]
  [ "$(git remote | grep -c chips)" -eq 1 ]
  [ "$(git --git-dir="$REMOTE/git/proj.git" rev-parse main)" = "$(git rev-parse main)" ]
}

@test "a name can be given instead of the folder name" {
  "$REPO_ROOT/bin/git-server" chips other
  [ -d "$REMOTE/git/other.git" ]
}

@test "no host prints usage and fails" {
  run "$REPO_ROOT/bin/git-server"
  [ "$status" -ne 0 ]
  [[ "$output" == *usage* ]]
}
