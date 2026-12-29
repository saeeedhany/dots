#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  command -v bwrap >/dev/null || skip "bubblewrap not installed"
  SB="$REPO_ROOT/bin/sandbox"
}

teardown() {
  [[ -n "${XVFB_PID:-}" ]] && kill "$XVFB_PID" 2>/dev/null
  [[ -n "${SLEEP_PID:-}" ]] && kill "$SLEEP_PID" 2>/dev/null
  teardown_fake_home
}

@test "inside, the real home is readable" {
  echo hello > "$HOME/real"
  run "$SB" cat "$HOME/real"
  [ "$status" -eq 0 ]
  [ "$output" = hello ]
}

@test "changes to home are thrown away on exit" {
  echo keep > "$HOME/real"
  run "$SB" sh -c 'echo new > ~/made; echo changed > ~/real; rm -f ~/real; mkdir ~/dir'
  [ "$status" -eq 0 ]
  [ ! -e "$HOME/made" ]
  [ ! -e "$HOME/dir" ]
  [ "$(cat "$HOME/real")" = keep ]
}

@test "the drop folder is real: what is saved there stays" {
  run "$SB" sh -c 'echo out > ~/sandbox/result'
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/sandbox/result")" = out ]
}

@test "the exit status of the command comes back out" {
  run "$SB" sh -c 'exit 7'
  [ "$status" -eq 7 ]
}

@test "real processes are hidden, so nothing inside can signal them" {
  sleep 300 & SLEEP_PID=$!
  run "$SB" sh -c "kill -0 $SLEEP_PID"
  [ "$status" -ne 0 ]
  kill -0 "$SLEEP_PID"
}

@test "/tmp and the runtime folder are private and empty" {
  probe="$(mktemp /tmp/sandbox-probe.XXXXXX)"
  run "$SB" sh -c "[ ! -e '$probe' ] && [ -z \"\$(ls -A \"\$XDG_RUNTIME_DIR\")\" ] && [ -z \"\${DBUS_SESSION_BUS_ADDRESS:-}\" ] && [ -z \"\${TMUX:-}\" ]"
  rm -f "$probe"
  [ "$status" -eq 0 ]
}

@test "the system is read only" {
  run "$SB" sh -c 'touch /etc/sandbox-probe || touch /usr/sandbox-probe'
  [ "$status" -ne 0 ]
}

@test "SANDBOX is set inside, so the prompt can show it" {
  run "$SB" sh -c 'echo "$SANDBOX"'
  [ "$output" = 1 ]
}

@test "the bash prompt says sandbox inside one" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run env SANDBOX=1 bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  [[ "$output" == *sandbox* ]]
  run env -u SANDBOX bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  [[ "$output" != *sandbox* ]]
}

@test "with no command it runs ~/.xinitrc on a new display in a window" {
  command -v Xvfb >/dev/null || skip "Xvfb not installed"
  command -v Xephyr >/dev/null || skip "Xephyr not installed"
  Xvfb :97 -screen 0 1280x800x24 -nolisten tcp >/dev/null 2>&1 & XVFB_PID=$!
  for i in $(seq 50); do [ -e /tmp/.X11-unix/X97 ] && break; sleep 0.1; done
  printf '#!/bin/sh\nxdpyinfo >/dev/null && echo "$DISPLAY" > ~/sandbox/display\necho x > ~/gone\n' > "$HOME/.xinitrc"
  chmod +x "$HOME/.xinitrc"
  DISPLAY=:97 run timeout 20 "$SB"
  [ "$status" -eq 0 ]
  d="$(cat "$HOME/sandbox/display")"
  [ -n "$d" ] && [ "$d" != :97 ]
  [ ! -e "$HOME/gone" ]
  [ ! -e "/tmp/.X11-unix/X${d#:}" ]
}

@test "a command gets no display, so it cannot change the real desktop" {
  DISPLAY=:0 run "$SB" sh -c 'echo "[${DISPLAY:-}]"'
  [ "$output" = "[]" ]
}

@test "-x shares the real display with a command, for a window" {
  DISPLAY=:0 run "$SB" -x sh -c 'echo "[${DISPLAY:-}]"'
  [ "$output" = "[:0]" ]
}

@test "with no X it says so instead of opening a window" {
  run env -u DISPLAY "$SB"
  [ "$status" -ne 0 ]
  [[ "$output" == *"no X"* ]]
}

@test "-h prints usage" {
  run "$SB" -h
  [ "$status" -eq 0 ]
  [[ "$output" == *"usage: sandbox"* ]]
}
