#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
  unset DISPLAY TMUX
  "$REPO_ROOT/theme" white >/dev/null
}

teardown() {
  tmux -L dots-test kill-server 2>/dev/null || true
  teardown_fake_home
}

@test "tmux theme file is flat: status lines use only the theme bg" {
  f="$HOME/.cache/theme/tmux.conf"
  grep -q 'status-style "bg=#e8e6e1' "$f"
  others=$(grep -E 'status|window-status' "$f" | grep -oE 'bg=#[0-9a-f]{6}' | grep -v 'bg=#e8e6e1' || true)
  [ -z "$others" ]
  grep -q $'\|' "$f" && return 1; true
}

@test "tmux.conf has no hardcoded colors and loads the theme file" {
  grep -qE '#[0-9a-fA-F]{6}' "$REPO_ROOT/config/tmux/tmux.conf" && return 1
  grep -qx 'source-file -q ~/.cache/theme/tmux.conf' "$REPO_ROOT/config/tmux/tmux.conf"
}

@test "a tmux server started with the config uses the theme" {
  tmux -L dots-test -f "$REPO_ROOT/config/tmux/tmux.conf" new -d
  run tmux -L dots-test show -g status-style
  [[ "$output" == *"#e8e6e1"* ]]
}

@test "bash prompt takes its colors from the theme" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  [[ "$output" == *"38;2;58;54;51"* ]]
}

@test "bash prompt falls back to the Onyx colors without a theme" {
  rm -rf "$HOME/.cache/theme"
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  [[ "$output" == *"38;2;204;195;184"* ]]
}

@test "over ssh the prompt starts with the host name in the theme blue" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  SSH_CONNECTION="1.2.3.4 5 6.7.8.9 22" run bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  blue=$(sed -n 's/^blue=#//p' "$HOME/.cache/theme/colors.sh")
  rgb=$(printf '%d;%d;%d' "0x${blue:0:2}" "0x${blue:2:2}" "0x${blue:4:2}")
  [[ "$output" == *"\\e]0;\\h: \\w"* ]]
  [[ "$output" == *"1;38;2;$rgb"*'\h'* ]]
}

@test "a local prompt shows no host name" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run env -u SSH_CONNECTION bash -ic 'printf "%s" "$PS1"' 2>/dev/null
  [[ "$output" != *'\h'* ]]
}

@test "the prompt mark turns red after a failed command and back after a good one" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic '_prompt_status 1; a=$_mark; _prompt_status 0; b=$_mark; [ "$a" = "$_c_err" ] && [ "$b" = "$_c_ok" ] && [ "$a" != "$b" ] && echo yes' 2>/dev/null
  [[ "$output" == *yes ]]
}

@test "the prompt shows how long a command took, only past five seconds" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic '
    _t0=$((SECONDS - 75)); _prompt_status 0; a=$_took
    _t0=$((SECONDS - 2)); _prompt_status 0; b=$_took
    _t0=$((SECONDS - 3700)); _prompt_status 0; c=$_took
    _prompt_status 0; d=$_took
    printf "[%s][%s][%s][%s]" "$a" "$b" "$c" "$d"' 2>/dev/null
  [[ "$output" == *"[ 1m15s][][ 1h1m][]" ]]
}

@test "PS0 stamps the start of each command and an empty line leaves no stale time" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic 'unset _t0; x="${PS0@P}"; [ -z "$x" ] && [ -n "$_t0" ] && _prompt_status 0 && [ -z "${_t0+set}" ] && echo yes' 2>/dev/null
  [[ "$output" == *yes ]]
}

@test "the prompt path keeps one letter of each parent folder" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  run bash -ic '
    for p in "$HOME" "$HOME/code/gits/saeeedhany/dots" "$HOME/.config/nvim" /etc/systemd/system / /usr; do
      _short_path "$p"; printf "[%s]" "$REPLY"
    done' 2>/dev/null
  [[ "$output" == *"[~][~/c/g/s/dots][~/.c/nvim][/e/s/system][/][/usr]" ]]
}

@test "the prompt shows the branch, a star for changes, and arrows for unpushed and unpulled commits" {
  ln -s "$REPO_ROOT/home/bashrc" "$HOME/.bashrc"
  g() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main "$@" >/dev/null 2>&1; }
  g init --bare "$HOME/origin.git"
  g clone "$HOME/origin.git" "$HOME/a"
  g -C "$HOME/a" commit --allow-empty -m one
  g -C "$HOME/a" push origin HEAD:main
  g clone "$HOME/origin.git" "$HOME/b"
  g -C "$HOME/b" commit --allow-empty -m two
  g -C "$HOME/b" push origin HEAD:main
  state() { (cd "$1" && bash -ic '_git_state; printf "[%s]" "$REPLY"' 2>/dev/null); }
  [[ "$(state "$HOME/a")" == *"[ main]" ]]
  touch "$HOME/a/new"
  [[ "$(state "$HOME/a")" == *"[ main*]" ]]
  g -C "$HOME/a" commit --allow-empty -m three
  g -C "$HOME/a" commit --allow-empty -m four
  g -C "$HOME/a" fetch
  [[ "$(state "$HOME/a")" == *"[ main* ↑2 ↓1]" ]]
  [[ "$(state "$HOME")" == *"[]" ]]
}

@test "a root shell says root in red before anything else" {
  grep -q 'EUID == 0' "$REPO_ROOT/home/bashrc"
  grep -q "red '#c2716a')m\\\\]root" "$REPO_ROOT/home/bashrc"
}

@test "tmux passes OSC 52 from programs to an outer st, so copies over ssh reach the clipboard" {
  tmux -L dots-test -f "$REPO_ROOT/config/tmux/tmux.conf" new -d
  [ "$(tmux -L dots-test show -gv set-clipboard)" = on ]
  tmux -L dots-test show -s terminal-features | grep -q 'st\*:clipboard'
}

@test "dunst gets a themed drop-in and dunstrc has no colors" {
  f="$HOME/.config/dunst/dunstrc.d/theme.conf"
  grep -q 'background = "#e8e6e1"' "$f"
  grep -q '\[urgency_critical\]' "$f"
  grep -qE '#[0-9a-fA-F]{6}' "$REPO_ROOT/config/dunst/dunstrc" && return 1; true
}

@test "zathura includes a themed file and zathurarc has no colors" {
  grep -qx 'set default-bg "#e8e6e1"' "$HOME/.config/zathura/theme"
  grep -qx 'include theme' "$REPO_ROOT/config/zathura/zathurarc"
  grep -qE '#[0-9a-fA-F]{6}' "$REPO_ROOT/config/zathura/zathurarc" && return 1; true
}

@test "ls colors follow the roles: folders are places, links are color6" {
  "$REPO_ROOT/theme" blue >/dev/null
  rgb() { local h; h=$(sed -n "s/^$1=#//p" "$REPO_ROOT/themes/blue"); printf '%d;%d;%d' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"; }
  ls_colors=$(bash --rcfile "$REPO_ROOT/home/bashrc" -i -c 'printf %s "$LS_COLORS"' 2>/dev/null)
  [[ "$ls_colors" == *"di=1;38;2;$(rgb blue):"* ]]
  [[ "$ls_colors" == *"ln=0;38;2;$(rgb color6):"* ]]
}

@test "notifications wear a thin frame and sit in the bottom right" {
  f="$HOME/.config/dunst/dunstrc.d/theme.conf"
  [ "$(grep -c 'frame_color = "#bcb6a7"' "$f")" -eq 2 ]
  grep -qx '    origin = bottom-right' "$REPO_ROOT/config/dunst/dunstrc"
  grep -qx '    offset = (12, 12)' "$REPO_ROOT/config/dunst/dunstrc"
  grep -qx '    frame_width = 1' "$REPO_ROOT/config/dunst/dunstrc"
}
