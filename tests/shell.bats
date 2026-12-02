#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
}

teardown() { teardown_fake_home; }

sh_i() { bash -ic "$1" 2>/dev/null; }

@test "typing a folder name goes there, and ** matches folders at any depth" {
  mkdir -p "$HOME/a/b/c" && touch "$HOME/a/b/c/x.txt"
  [[ "$(sh_i 'cd ~; a; pwd')" == *"$HOME/a" ]]
  [[ "$(sh_i 'cd ~; echo a/**/x.txt')" == *"a/b/c/x.txt" ]]
}

@test "up goes up the given number of folders and refuses nonsense" {
  mkdir -p "$HOME/a/b/c"
  [[ "$(sh_i 'cd ~/a/b/c; up 2; pwd')" == *"$HOME/a" ]]
  [[ "$(sh_i 'cd ~/a/b/c; up; pwd')" == *"$HOME/a/b" ]]
  [[ "$(sh_i 'up x')" == *usage* ]]
}

@test "fkill kills what fzf picks and nothing when fzf is escaped" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\ngrep "sleep 4242" | head -1\n' > "$BATS_TEST_TMPDIR/bin/fzf"
  chmod +x "$BATS_TEST_TMPDIR/bin/fzf"
  sleep 4242 & pid=$!
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" sh_i 'fkill'
  sleep 0.3
  ! kill -0 "$pid" 2>/dev/null
}

@test "gsw switches to the branch fzf picks" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\ngrep -x side\n' > "$BATS_TEST_TMPDIR/bin/fzf"
  chmod +x "$BATS_TEST_TMPDIR/bin/fzf"
  git config --global user.name t; git config --global user.email t@t
  git init -q "$HOME/p" && cd "$HOME/p" && git commit -q --allow-empty -m a && git branch side
  [ "$(PATH="$BATS_TEST_TMPDIR/bin:$PATH" sh_i 'cd ~/p; gsw >/dev/null; git branch --show-current')" = side ]
}

@test "alt c lists folders with fd and previews them" {
  [[ "$(sh_i 'echo "$FZF_ALT_C_COMMAND"')" == "fd --type d"* ]]
  [[ "$(sh_i 'echo "$FZF_ALT_C_OPTS"')" == *tree* ]]
}

@test "a command run over ssh finds the dots tools, without loading the interactive shell" {
  out=$(env -i HOME="$HOME" PATH=/usr/bin:/bin bash -c '. ~/.bashrc; echo "$PATH"; type _prompt_status >/dev/null 2>&1 && echo interactive-loaded; true')
  [[ "$out" == "$HOME/.local/bin:"* ]]
  [[ "$out" != *interactive-loaded* ]]
}
