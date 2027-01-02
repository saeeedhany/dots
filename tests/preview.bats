#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  export FZF_PREVIEW_COLUMNS=40 FZF_PREVIEW_LINES=20 TERM=st-256color
}

@test "preview draws a picture as sixel sized to the preview pane" {
  magick -size 64x64 xc:red "$BATS_TEST_TMPDIR/red dot.png"
  run "$REPO_ROOT/bin/preview" "$BATS_TEST_TMPDIR/red dot.png"
  [ "$status" -eq 0 ]
  [[ "$output" == *$'\eP'*q* ]]
}

@test "preview shows text files through bat" {
  printf 'hello\nworld\n' > "$BATS_TEST_TMPDIR/note.txt"
  run "$REPO_ROOT/bin/preview" "$BATS_TEST_TMPDIR/note.txt"
  [ "$status" -eq 0 ]
  [[ "$output" == *hello* ]]
  [[ "$output" != *$'\eP'* ]]
}

@test "preview falls back to text blocks on the bare console, which has no sixel" {
  magick -size 64x64 xc:red "$BATS_TEST_TMPDIR/red.png"
  TERM=linux run "$REPO_ROOT/bin/preview" "$BATS_TEST_TMPDIR/red.png"
  [ "$status" -eq 0 ]
  [ -n "$output" ]
  [[ "$output" != *$'\eP'* ]]
}

@test "fe previews files through preview" {
  grep -A3 '^fe()' "$REPO_ROOT/home/bashrc" | grep -q "preview {}"
}

@test "chafa, which draws the pictures, is in the package list" {
  grep -qx chafa "$REPO_ROOT/packages/pacman.txt"
}
