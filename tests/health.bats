#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  export HEALTH_SYS="$BATS_TEST_TMPDIR/sys" HEALTH_PROC="$BATS_TEST_TMPDIR/proc"
  mkdir -p "$HEALTH_PROC" "$HEALTH_SYS/class/thermal/thermal_zone0" "$HEALTH_SYS/class/thermal/thermal_zone1"
  printf '93784.21 1000.00\n' > "$HEALTH_PROC/uptime"
  printf '0.12 0.10 0.05 1/200 999\n' > "$HEALTH_PROC/loadavg"
  printf 'MemTotal:        3880000 kB\nMemFree:  100 kB\nMemAvailable:    3400000 kB\n' > "$HEALTH_PROC/meminfo"
  echo 41000 > "$HEALTH_SYS/class/thermal/thermal_zone0/temp"
  echo 52000 > "$HEALTH_SYS/class/thermal/thermal_zone1/temp"
}

teardown() { teardown_fake_home; }

@test "health shows uptime, load, memory, disk and the hottest sensor" {
  run "$REPO_ROOT/bin/health"
  [ "$status" -eq 0 ]
  [[ "${lines[0]}" == *"up 1d 2h 3m, load 0.12 0.10 0.05" ]]
  [ "${lines[1]}" = "memory   469M used of 3.7G" ]
  [[ "${lines[2]}" == disk* ]]
  [ "${lines[3]}" = "temp     52°C" ]
}

@test "a machine without a battery shows no battery line, one with it does" {
  run "$REPO_ROOT/bin/health"
  [[ "$output" != *battery* ]]
  mkdir -p "$HEALTH_SYS/class/power_supply/BAT0"
  echo 87 > "$HEALTH_SYS/class/power_supply/BAT0/capacity"
  echo Charging > "$HEALTH_SYS/class/power_supply/BAT0/status"
  run "$REPO_ROOT/bin/health"
  [[ "$output" == *"battery  87% charging"* ]]
}

@test "health host runs health on that host over ssh" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\necho "ssh $*"\n' > "$BATS_TEST_TMPDIR/bin/ssh"
  chmod +x "$BATS_TEST_TMPDIR/bin/ssh"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPO_ROOT/bin/health" chips
  [ "$output" = 'ssh chips $HOME/.local/bin/health' ]
}
