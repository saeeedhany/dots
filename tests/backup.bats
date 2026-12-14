#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  REMOTE="$BATS_TEST_TMPDIR/chips-home"
  FAKE="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$REMOTE" "$FAKE"
  cat > "$FAKE/ssh" <<SSH
#!/bin/sh
while [ \$# -gt 0 ]; do
  case "\$1" in -o) shift 2 ;; -*) shift ;; *) break ;; esac
done
shift
cd "$REMOTE" && exec sh -c "\$*"
SSH
  printf '#!/bin/sh\n' > "$FAKE/notify-send"
  chmod +x "$FAKE"/*
  export PATH="$FAKE:$PATH" BACKUP_NAME=potato
  mkdir -p "$HOME/code/app/node_modules/dep" "$HOME/notes" "$HOME/downloads"
  echo source > "$HOME/code/app/main.c"
  echo junk > "$HOME/code/app/node_modules/dep/x.js"
  echo idea > "$HOME/notes/today.txt"
  echo big > "$HOME/downloads/thing.iso"
}

teardown() { teardown_fake_home; }

b() { "$REPO_ROOT/bin/backup" "$@"; }
snap() { printf '%s/backups/potato/%s' "$REMOTE" "$1"; }

@test "the first backup lands in a dated snapshot with latest pointing at it, without build junk" {
  BACKUP_TODAY=2026-12-02 run b
  [ "$status" -eq 0 ]
  [ "$(cat "$(snap 2026-12-02)/code/app/main.c")" = source ]
  [ "$(cat "$(snap 2026-12-02)/notes/today.txt")" = idea ]
  [ ! -e "$(snap 2026-12-02)/code/app/node_modules" ]
  [ ! -e "$(snap 2026-12-02)/downloads" ]
  [ "$(readlink "$(snap latest)")" = 2026-12-02 ]
  [ ! -e "$(snap 2026-12-02.partial)" ]
}

@test "a run within 20 days does nothing, --force runs anyway" {
  BACKUP_TODAY=2026-12-02 b >/dev/null
  echo changed > "$HOME/notes/today.txt"
  BACKUP_TODAY=2026-12-02 run b
  [[ "$output" == *"already"*"due 2026-12-22"* ]]
  BACKUP_TODAY=2026-12-21 run b
  [[ "$output" == *"already"* ]]
  [ ! -e "$(snap 2026-12-21)" ]
  [ "$(cat "$(snap 2026-12-02)/notes/today.txt")" = idea ]
  BACKUP_TODAY=2026-12-02 b --force >/dev/null
  [ "$(cat "$(snap 2026-12-02)/notes/today.txt")" = changed ]
}

@test "the timer's run backs up once 20 days have passed" {
  BACKUP_TODAY=2026-12-02 b >/dev/null
  BACKUP_TODAY=2026-12-21 run b --auto
  [ -z "$output" ]
  BACKUP_TODAY=2026-12-22 b --auto >/dev/null
  [ -e "$(snap 2026-12-22)/notes/today.txt" ]
  [ "$(readlink "$(snap latest)")" = 2026-12-22 ]
}

@test "the next snapshot keeps the old one and shares unchanged files with it" {
  BACKUP_TODAY=2026-12-02 b >/dev/null
  echo new > "$HOME/notes/today.txt"
  BACKUP_TODAY=2026-12-22 b >/dev/null
  [ "$(cat "$(snap 2026-12-02)/notes/today.txt")" = idea ]
  [ "$(cat "$(snap 2026-12-22)/notes/today.txt")" = new ]
  [ "$(stat -c %i "$(snap 2026-12-02)/code/app/main.c")" = "$(stat -c %i "$(snap 2026-12-22)/code/app/main.c")" ]
  [ "$(readlink "$(snap latest)")" = 2026-12-22 ]
}

@test "prune keeps the last 14 days and the newest of each of the last 12 months" {
  mkdir -p "$REMOTE/backups/potato"
  for d in 2025-10-05 2025-10-20 2025-11-30 2026-10-01 2026-10-31; do mkdir "$(snap $d)"; done
  for i in $(seq -w 1 20); do mkdir "$(snap 2026-11-$i)"; done
  BACKUP_TODAY=2026-12-02 BACKUP_KEEP_MONTHS=3 run b prune
  [ "$status" -eq 0 ]
  kept=$(ls "$REMOTE/backups/potato" | paste -sd' ')
  [[ "$kept" == "2026-10-31 2026-11-07 "* ]]
  [ "$(ls "$REMOTE/backups/potato" | grep -c '^2026-11')" -eq 14 ]
  [ ! -e "$(snap 2025-10-05)" ]
  [ ! -e "$(snap 2026-10-01)" ]
  [ ! -e "$(snap 2025-11-30)" ]
}

@test "a backup interrupted on an earlier day leaves no partial folder behind" {
  mkdir -p "$(snap 2026-11-30.partial)/junk"
  BACKUP_TODAY=2026-12-02 b >/dev/null
  [ ! -e "$(snap 2026-11-30.partial)" ]
  [ -d "$(snap 2026-12-02)" ]
}

@test "today's own partial is resumed, not thrown away" {
  mkdir -p "$(snap 2026-12-02.partial)/code/app"
  echo half > "$(snap 2026-12-02.partial)/code/app/main.c"
  BACKUP_TODAY=2026-12-02 b >/dev/null
  [ "$(cat "$(snap 2026-12-02)/code/app/main.c")" = source ]
  [ ! -e "$(snap 2026-12-02.partial)" ]
}

@test "a dropped connection cannot hang a backup forever" {
  grep -q 'ServerAliveInterval=15' "$REPO_ROOT/bin/backup"
  grep -q -- '--timeout=300' "$REPO_ROOT/bin/backup"
  grep -qx 'TimeoutStartSec=6h' "$REPO_ROOT/systemd/backup.service"
}

@test "restore copies a path out of a snapshot into ~/restored without touching the original" {
  BACKUP_TODAY=2026-12-02 b >/dev/null
  echo ruined > "$HOME/notes/today.txt"
  run b restore notes/today.txt
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/restored/2026-12-02/notes/today.txt")" = idea ]
  [ "$(cat "$HOME/notes/today.txt")" = ruined ]
}

@test "the timer's run is silent when the server is away; a manual run says so" {
  printf '#!/bin/sh\nexit 255\n' > "$FAKE/ssh"
  run b --auto
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  run b
  [ "$status" -eq 1 ]
  [[ "$output" == *"not reachable"* ]]
}

@test "a paths file replaces the default list" {
  mkdir -p "$HOME/.config/backup"
  printf '# mine\nnotes\n' > "$HOME/.config/backup/paths"
  BACKUP_TODAY=2026-12-02 b >/dev/null
  [ -e "$(snap 2026-12-02)/notes/today.txt" ]
  [ ! -e "$(snap 2026-12-02)/code" ]
}

@test "status reports the last backup; the hourly timer and its service are linked" {
  run b status
  [[ "$output" == "no backup yet" ]]
  BACKUP_TODAY=2026-12-02 b >/dev/null
  run b status
  [[ "$output" == "last backup: "*" to chips:backups/potato" ]]
  source "$REPO_ROOT/lib/log.sh"; source "$REPO_ROOT/lib/link.sh"
  link_map | grep -qF "systemd/backup.timer"$'\t'"$HOME/.config/systemd/user/backup.timer"
  grep -qx 'OnCalendar=hourly' "$REPO_ROOT/systemd/backup.timer"
  grep -qx 'Persistent=true' "$REPO_ROOT/systemd/backup.timer"
}

pulled() { printf '%s/.local/share/backup/chips/%s' "$HOME" "$1"; }
chips_snap() { mkdir -p "$REMOTE/services/snapshots"; echo "$2" > "$REMOTE/services/snapshots/chips-$1.tar.gz"; }

@test "pull copies the server's own snapshots home and marks them as pulled" {
  chips_snap 2026-12-13 old
  chips_snap 2026-12-14 new
  run b pull
  [ "$status" -eq 0 ]
  [ "$(cat "$(pulled chips-2026-12-14.tar.gz)")" = new ]
  [ "$(cat "$(pulled chips-2026-12-13.tar.gz)")" = old ]
  [ -e "$REMOTE/services/snapshots/.pulled" ]
  [ ! -e "$(pulled .pulled)" ]
  [[ "$output" == *"chips-2026-12-14.tar.gz"* ]]
}

@test "pull keeps copies the server has dropped, and only the newest 30" {
  for i in $(seq -w 1 30); do chips_snap 2026-11-$i s; done
  b pull >/dev/null
  rm "$REMOTE/services/snapshots/chips-2026-11-01.tar.gz"
  chips_snap 2026-12-01 s
  b pull >/dev/null
  [ "$(ls "$(pulled '')" | wc -l)" -eq 30 ]
  [ ! -e "$(pulled chips-2026-11-01.tar.gz)" ]
  [ -e "$(pulled chips-2026-11-02.tar.gz)" ]
  [ -e "$(pulled chips-2026-12-01.tar.gz)" ]
}

@test "the timer's run pulls even when the home backup is not due" {
  BACKUP_TODAY=2026-12-02 b >/dev/null
  chips_snap 2026-12-03 fresh
  BACKUP_TODAY=2026-12-03 run b --auto
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ "$(cat "$(pulled chips-2026-12-03.tar.gz)")" = fresh ]
}

@test "pull says so when the server has nothing to pull or is away" {
  run b pull
  [ "$status" -eq 1 ]
  [[ "$output" == *"no services/snapshots"* ]]
  printf '#!/bin/sh\nexit 255\n' > "$FAKE/ssh"
  run b pull
  [ "$status" -eq 1 ]
  [[ "$output" == *"not reachable"* ]]
}
