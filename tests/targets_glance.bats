#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  STUB="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$STUB"
  cat > "$STUB/ssh" <<'SSH'
#!/bin/sh
printf '%s\n' "$*" >> "$BATS_TEST_TMPDIR/ssh.calls"
cat > "$BATS_TEST_TMPDIR/ssh.stdin"
SSH
  chmod +x "$STUB/ssh"
  export PATH="$STUB:$PATH" BATS_TEST_TMPDIR
}

teardown() { teardown_fake_home; }

@test "glance gets the theme as hsl colors, light for a light theme" {
  "$REPO_ROOT/theme" white >/dev/null
  f="$HOME/.cache/theme/glance.yml"
  grep -qx '  light: true' "$f"
  grep -qx '  background-color: 43 13 90' "$f"
  grep -qx '  primary-color: 33 37 36' "$f"
  grep -qx '  contrast-multiplier: 1.0' "$f"
  grep -qx '  custom-css-file: /assets/user.css' "$f"
}

@test "glance is dark for a dark theme" {
  "$REPO_ROOT/theme" black >/dev/null
  f="$HOME/.cache/theme/glance.yml"
  grep -qx '  light: false' "$f"
  grep -qx '  background-color: 40 7 9' "$f"
  grep -qx '  primary-color: 40 42 59' "$f"
}

@test "glance stays local when the server is not in the ssh config" {
  "$REPO_ROOT/theme" white >/dev/null
  [ ! -e "$BATS_TEST_TMPDIR/ssh.calls" ]
}

@test "glance sends the theme to the server named in the ssh config" {
  mkdir -p "$HOME/.ssh"
  printf 'Host chips\n\tHostName 127.0.0.1\n' > "$HOME/.ssh/config"
  "$REPO_ROOT/theme" white >/dev/null
  grep -q 'chips' "$BATS_TEST_TMPDIR/ssh.calls"
  grep -qx '  background-color: 43 13 90' "$BATS_TEST_TMPDIR/ssh.stdin"
}

@test "glance follows GLANCE_HOST" {
  mkdir -p "$HOME/.ssh"
  printf 'Host box\n\tHostName 127.0.0.1\n' > "$HOME/.ssh/config"
  GLANCE_HOST=box "$REPO_ROOT/theme" white >/dev/null
  grep -q 'box' "$BATS_TEST_TMPDIR/ssh.calls"
}

@test "glance writes the file itself when theme runs on the server" {
  mkdir -p "$HOME/services/glance"
  GLANCE_HOST="$(hostname)" "$REPO_ROOT/theme" white >/dev/null
  grep -qx '  light: true' "$HOME/services/glance/theme.yml"
  [ ! -e "$BATS_TEST_TMPDIR/ssh.calls" ]
}

@test "an offline server does not fail the theme" {
  mkdir -p "$HOME/.ssh"
  printf 'Host chips\n\tHostName 127.0.0.1\n' > "$HOME/.ssh/config"
  printf '#!/bin/sh\nexit 255\n' > "$STUB/ssh"
  run "$REPO_ROOT/theme" white
  [ "$status" -eq 0 ]
  [[ "$output" == *"chips is offline"* ]]
}
