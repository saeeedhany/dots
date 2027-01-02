#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
}

teardown() { teardown_fake_home; }

nnn_env() { env -i HOME="$HOME" PATH="$PATH" TERM=st-256color bash -ic "$1" 2>/dev/null; }

@test "nnn starts in detail mode with hidden files, opens text in the editor, picks its own preview pipe and shows owners" {
  run nnn_env 'echo "$NNN_OPTS"'
  [ "$output" = adeHU ]
}

@test "nnn colors come from the terminal palette, so they follow the theme like ls does" {
  run nnn_env 'echo "$NNN_FCOLORS|$NNN_COLORS"'
  [ "$output" = '050504030000060801050508|#03040206;3426' ]
}

@test "nnn bookmarks point at code, downloads, pictures, videos and the dots and suckless repos" {
  run nnn_env 'echo "$NNN_BMS"'
  [[ "$output" == *"c:$HOME/code"* ]]
  [[ "$output" == *"d:$HOME/downloads"* ]]
  [[ "$output" == *"p:$HOME/pictures"* ]]
  [[ "$output" == *"v:$HOME/videos"* ]]
  [[ "$output" == *"D:$REPO_ROOT"* ]]
  [[ "$output" == *"s:$(dirname "$REPO_ROOT")/suckless"* ]]
}

@test "nnn trashes with gio instead of deleting, like the rest of the desktop" {
  run nnn_env 'echo "$NNN_TRASH"'
  [ "$output" = 2 ]
}

@test "nnn plugins: preview, fuzzy open, diff and git root, each shipped with nnn" {
  run nnn_env 'echo "$NNN_PLUG"'
  [ "$output" = 'p:preview-tui;o:fzopen;d:diffs;g:gitroot' ]
  for p in preview-tui fzopen diffs gitroot; do
    [ "$(readlink "$REPO_ROOT/config/nnn/plugins/$p")" = "/usr/share/nnn/plugins/$p" ]
  done
  [ "$(ls "$REPO_ROOT/config/nnn/plugins" | wc -l)" -eq 4 ]
}

@test "the preview pane draws pictures and plays video through sixel, and opens in st outside tmux" {
  run nnn_env 'echo "$NNN_PREVIEWIMGPROG|$NNN_PREVIEWVIDEO|$NNN_TERMINAL|$NNN_BATTHEME"'
  [ "$output" = 'chafa -f sixel|sixel|st|ansi' ]
}

@test "n opens nnn and leaves the shell in the folder nnn quit in" {
  mkdir -p "$BATS_TEST_TMPDIR/bin" "$HOME/somewhere"
  printf '#!/bin/sh\nmkdir -p "${NNN_TMPFILE%%/*}"\nprintf "cd %%s" "%s" > "$NNN_TMPFILE"\n' "$HOME/somewhere" > "$BATS_TEST_TMPDIR/bin/nnn"
  chmod +x "$BATS_TEST_TMPDIR/bin/nnn"
  run env -i HOME="$HOME" PATH="$BATS_TEST_TMPDIR/bin:$PATH" TERM=st-256color bash -ic 'n; pwd' 2>/dev/null
  [ "${lines[-1]}" = "$HOME/somewhere" ]
}

@test "nnn keeps its sessions and the last folder out of git" {
  git -C "$REPO_ROOT" check-ignore -q config/nnn/sessions/x
  git -C "$REPO_ROOT" check-ignore -q config/nnn/.lastd
  git -C "$REPO_ROOT" check-ignore -q config/nnn/bookmarks/x
  ! git -C "$REPO_ROOT" check-ignore -q config/nnn/plugins/fzopen
}

@test "every nnn setting lives in bashrc, none in bash_profile" {
  grep -q NNN "$REPO_ROOT/home/bash_profile" && return 1
  true
}
