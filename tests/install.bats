#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  setup_fake_home
}

teardown() { teardown_fake_home; }

@test "--dry-run --yes runs every step in order and changes nothing" {
  run "$REPO_ROOT/install.sh" --dry-run --yes
  [ "$status" -eq 0 ]
  order=$(printf '%s\n' "$output" | grep -oE '== [a-z]+' | cut -c4- | paste -sd' ')
  [ "$order" = "check packages aur suckless lock links folders defaults touchpad wallpapers fonts theme ayn network verify" ]
  [ -z "$(ls -A "$HOME")" ]
}

@test "--only links creates links and runs no other step" {
  run "$REPO_ROOT/install.sh" --only links --yes
  [ "$status" -eq 0 ]
  [ -L "$HOME/.bashrc" ]
  [ "$(printf '%s\n' "$output" | grep -oE '== [a-z]+' | cut -c4- | paste -sd' ')" = "links" ]
}

@test "--skip removes steps" {
  run "$REPO_ROOT/install.sh" --dry-run --yes --skip packages,aur
  [ "$status" -eq 0 ]
  [[ "$output" != *"== packages"* ]]
  [[ "$output" != *"== aur"* ]]
  [[ "$output" == *"== links"* ]]
}

@test "on void the packages come from void.txt and the aur step fetches what void lacks" {
  DOTS_DISTRO=void run "$REPO_ROOT/install.sh" --dry-run --yes --only check,packages,aur,fonts
  [ "$status" -eq 0 ]
  [[ "$output" == *"distro: void"* ]]
  [[ "$output" == *"xbps-install -S base-devel"* ]]
  order=$(printf '%s\n' "$output" | grep -oE 'update xbps|update the system|xbps-install -S base-devel' | paste -sd,)
  [ "$order" = "update xbps,update the system,xbps-install -S base-devel" ]
  [[ "$output" != *"pacman -S"* ]]
  [[ "$output" != *"yay"* ]]
  [[ "$output" == *"enable the dbus service"* || ! -d /var/service ]]
  [[ "$output" == *"npm language servers"* ]]
}

@test "--all on void without a void snapshot says how to make one" {
  DOTS_DISTRO=void run "$REPO_ROOT/install.sh" --dry-run --yes --all --only packages
  [ -e "$REPO_ROOT/packages/all-void.txt" ] && skip "a void snapshot exists"
  [ "$status" -eq 1 ]
  [[ "$output" == *"sync.sh --apply"* ]]
}

@test "a machine with neither pacman nor xbps is refused" {
  mkdir -p "$BATS_TEST_TMPDIR/empty"
  for c in readlink dirname; do ln -s "$(command -v "$c")" "$BATS_TEST_TMPDIR/empty/$c"; done
  bash_bin="$(command -v bash)"
  PATH="$BATS_TEST_TMPDIR/empty" run "$bash_bin" "$REPO_ROOT/install.sh" --dry-run --yes --only check
  [ "$status" -eq 1 ]
  [[ "$output" == *"Arch or Void"* ]]
}

@test "sync.sh on void snapshots xbps packages without their versions" {
  mkdir -p "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/snap"
  printf '#!/bin/sh\nprintf "base-system-0.114_2\\nlibX11-devel-1.8.10_1\\n"\n' > "$BATS_TEST_TMPDIR/bin/xbps-query"
  chmod +x "$BATS_TEST_TMPDIR/bin/xbps-query"
  PACKAGES_DIR="$BATS_TEST_TMPDIR/snap" PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPO_ROOT/sync.sh" --apply
  [ "$status" -eq 0 ]
  grep -qx base-system "$BATS_TEST_TMPDIR/snap/all-void.txt"
  grep -qx libX11-devel "$BATS_TEST_TMPDIR/snap/all-void.txt"
  [ ! -e "$BATS_TEST_TMPDIR/snap/all-native.txt" ]
}

@test "a normal install never runs the server step" {
  run "$REPO_ROOT/install.sh" --dry-run --yes
  [[ "$output" != *"== server"* ]]
}

@test "--server adds the server step after verify" {
  run "$REPO_ROOT/install.sh" --dry-run --yes --server
  [ "$status" -eq 0 ]
  order=$(printf '%s\n' "$output" | grep -oE '== [a-z]+' | cut -c4- | tail -2 | paste -sd' ')
  [ "$order" = "verify server" ]
}

@test "server on void: sshd and docker under runit, key only ssh, lid ignored, wifi awake, ~/git" {
  mkdir -p "$HOME/.ssh" && echo 'ssh-ed25519 AAAA x' > "$HOME/.ssh/authorized_keys"
  DOTS_DISTRO=void run "$REPO_ROOT/install.sh" --dry-run --yes --only server
  [ "$status" -eq 0 ]
  [[ "$output" == *"xbps-install -S"*"openssh"*"docker"* || "$output" != *"xbps-install"* ]]
  [[ "$output" == *"write /etc/ssh/sshd_config.d/key-only.conf"* ]]
  [[ "$output" == *"check the sshd config"* ]]
  [[ "$output" == *"write /etc/elogind/logind.conf.d/server.conf"* ]]
  [[ "$output" == *"mkdir ~/git"* ]]
}

@test "server on arch uses systemd and its logind drop-in" {
  mkdir -p "$HOME/.ssh" && echo 'ssh-ed25519 AAAA x' > "$HOME/.ssh/authorized_keys"
  DOTS_DISTRO=arch run "$REPO_ROOT/install.sh" --dry-run --yes --only server
  [ "$status" -eq 0 ]
  [[ "$output" == *"enable the sshd service"* ]]
  [[ "$output" == *"enable the docker service"* ]]
  [[ "$output" == *"enable the tailscaled service"* ]]
  [[ "$output" == *"write /etc/systemd/logind.conf.d/server.conf"* ]]
  [[ "$output" != *"rc.local"* ]]
}

@test "server keeps password logins on when no key is installed yet, so nobody is locked out" {
  DOTS_DISTRO=void run "$REPO_ROOT/install.sh" --dry-run --yes --only server
  [ "$status" -eq 0 ]
  [[ "$output" != *"key-only.conf"* ]]
  [[ "$output" == *"ssh-copy-id"* ]]
}

@test "an unknown flag exits non-zero with usage" {
  run "$REPO_ROOT/install.sh" --bogus
  [ "$status" -ne 0 ]
  [[ "$output" == *"usage"* ]]
}

@test "an unknown step name is refused" {
  run "$REPO_ROOT/install.sh" --only nope --yes
  [ "$status" -ne 0 ]
}

@test "running as root is refused" {
  FAKE_EUID=0 run "$REPO_ROOT/install.sh" --only check --yes
  [ "$status" -eq 1 ]
  [[ "$output" == *"root"* ]]
}

@test "verify fails in an empty home and names what is missing" {
  run "$REPO_ROOT/install.sh" --only verify --yes
  [ "$status" -eq 1 ]
  [[ "$output" == *".bashrc"* ]]
  [[ "$output" == *".config/theme"* ]]
}

@test "--theme sets the theme the theme step applies" {
  run "$REPO_ROOT/install.sh" --dry-run --yes --only theme --theme black
  [ "$status" -eq 0 ]
  [[ "$output" == *"theme black"* ]]
}

@test "sync.sh keeps native and AUR snapshots apart" {
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  cat > "$BATS_TEST_TMPDIR/bin/pacman" <<'STUB'
#!/bin/sh
case "$1" in
  -Qqen) printf 'base\nnewpkg\n' ;;
  -Qqem) printf 'cursor-bin\n' ;;
esac
STUB
  chmod +x "$BATS_TEST_TMPDIR/bin/pacman"
  printf '# header\nbase\noldpkg\n' > "$BATS_TEST_TMPDIR/all-native.txt"
  printf '# header\n' > "$BATS_TEST_TMPDIR/all-aur.txt"
  export PACKAGES_DIR="$BATS_TEST_TMPDIR"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPO_ROOT/sync.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"+ newpkg"* ]]
  [[ "$output" == *"- oldpkg"* ]]
  [[ "$output" == *"+ cursor-bin"* ]]
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPO_ROOT/sync.sh" --apply
  grep -qx newpkg "$BATS_TEST_TMPDIR/all-native.txt"
  grep -qx cursor-bin "$BATS_TEST_TMPDIR/all-aur.txt"
  grep -qx cursor-bin "$BATS_TEST_TMPDIR/all-native.txt" && return 1
  grep -qx oldpkg "$BATS_TEST_TMPDIR/all-native.txt" && return 1; true
}

@test "--all sends native packages to pacman and AUR ones to yay" {
  run "$REPO_ROOT/install.sh" --dry-run --yes --all --only packages,aur
  [ "$status" -eq 0 ]
  pac=$(printf '%s\n' "$output" | grep 'pacman -S')
  yay=$(printf '%s\n' "$output" | grep 'yay -S')
  aur1=$(grep -v '^#' "$REPO_ROOT/packages/all-aur.txt" | grep . | head -1)
  [ -n "$aur1" ]
  [[ "$yay" == *"$aur1"* ]]
  [[ "$pac" != *" $aur1 "* ]]
}

@test "install puts ~/.local/bin on PATH for its own steps" {
  PATH="/usr/local/bin:/usr/bin:/bin" run "$REPO_ROOT/install.sh" --only links,verify --yes
  [[ "$output" != *"not on PATH: theme"* ]]
}

@test "sync.sh --apply works when no snapshot exists yet" {
  mkdir -p "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/empty"
  printf '#!/bin/sh\necho base\n' > "$BATS_TEST_TMPDIR/bin/pacman"
  chmod +x "$BATS_TEST_TMPDIR/bin/pacman"
  PACKAGES_DIR="$BATS_TEST_TMPDIR/empty" PATH="$BATS_TEST_TMPDIR/bin:$PATH" run "$REPO_ROOT/sync.sh" --apply
  [ "$status" -eq 0 ]
  grep -qx base "$BATS_TEST_TMPDIR/empty/all-native.txt"
}

@test "lock installs slock setuid root, since xinitrc locks the screen with it" {
  body=$(awk '/^step_lock\(\)/,/^}/' "$REPO_ROOT/install.sh")
  [[ "$body" == *'sudo make -C "$SUCKLESS_DIR/slock" install'* ]]
  grep -q 'xss-lock -- slock' "$REPO_ROOT/home/xinitrc"
  run "$REPO_ROOT/install.sh" --dry-run --yes --only lock
  [ "$status" -eq 0 ]
  [[ "$output" == *"install slock setuid root"* ]]
}

@test "verify names slock when it is missing" {
  run "$REPO_ROOT/install.sh" --only verify --yes
  [[ "$output" == *"not on PATH: slock"* ]] || command -v slock >/dev/null
}

@test "suckless builds and installs without root" {
  body=$(awk '/^step_suckless\(\)/,/^}/' "$REPO_ROOT/install.sh")
  [[ "$body" == *'make -C "$SUCKLESS_DIR" install'* ]]
  [[ "$body" != *sudo* ]]
}

@test "ayn is cloned next to dots and installed without root" {
  run env -u AYN_DIR "$REPO_ROOT/install.sh" --dry-run --yes --only ayn
  [ "$status" -eq 0 ]
  [[ "$output" == *"clone https://github.com/saeeedhany/ayn"* || "$output" == *"update $(dirname "$REPO_ROOT")/ayn"* ]]
  [[ "$output" == *"install ayn"* ]]
  [[ "$(awk '/^step_ayn\(\)/,/^}/' "$REPO_ROOT/install.sh")" != *sudo* ]]
}

@test "ayn is updated in place, and a failed build does not stop the install" {
  src="$BATS_TEST_TMPDIR/src"
  git init -q "$src"
  printf '#!/bin/sh\necho built >> "$HOME/built"\n' > "$src/install.sh"
  chmod +x "$src/install.sh"
  git -C "$src" add . && git -C "$src" -c user.name=t -c user.email=t@t commit -qm one
  export AYN_URL="$src" AYN_DIR="$BATS_TEST_TMPDIR/ayn"
  run "$REPO_ROOT/install.sh" --yes --only ayn
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/built")" = built ]
  printf '#!/bin/sh\nexit 1\n' > "$src/install.sh"
  git -C "$src" -c user.name=t -c user.email=t@t commit -qam two
  run "$REPO_ROOT/install.sh" --yes --only ayn,folders
  [ "$status" -eq 0 ]
  [[ "$output" == *"ayn did not install"* ]]
  [ -z "$(ls -d "$AYN_DIR".bak.* 2>/dev/null)" ]
}

@test "a repo cloned over ssh is updated, not moved aside" {
  local dir="$BATS_TEST_TMPDIR/ayn" url
  git init -q "$dir"
  git -C "$dir" remote add origin placeholder
  for url in https://github.com/saeeedhany/ayn https://github.com/saeeedhany/ayn.git \
    git@github.com:saeeedhany/ayn.git ssh://git@github.com/saeeedhany/ayn.git; do
    git -C "$dir" remote set-url origin "$url"
    AYN_DIR="$dir" run "$REPO_ROOT/install.sh" --dry-run --yes --only ayn
    [[ "$output" == *"update $dir"* ]]
    [[ "$output" != *"back up"* ]]
  done
}

@test "a different repo in the way is still moved aside" {
  local dir="$BATS_TEST_TMPDIR/ayn" url
  git init -q "$dir"
  git -C "$dir" remote add origin placeholder
  for url in git@github.com:someone/ayn.git git@github.com:saeeedhany/ayn-old.git git@example.com:saeeedhany/ayn.git; do
    git -C "$dir" remote set-url origin "$url"
    AYN_DIR="$dir" run "$REPO_ROOT/install.sh" --dry-run --yes --only ayn
    [[ "$output" == *"back up $dir"* ]]
    [[ "$output" == *"clone https://github.com/saeeedhany/ayn"* ]]
  done
}

@test "verify names ayn when it is missing" {
  run "$REPO_ROOT/install.sh" --only verify --yes
  [[ "$output" == *"not on PATH: ayn"* ]] || command -v ayn >/dev/null
}

@test "folders writes lowercase user dirs, sends the unused ones home, and makes the folders" {
  run "$REPO_ROOT/install.sh" --only folders --yes
  [ "$status" -eq 0 ]
  f="$HOME/.config/user-dirs.dirs"
  grep -qx 'XDG_DOWNLOAD_DIR="$HOME/downloads"' "$f"
  grep -qx 'XDG_DOCUMENTS_DIR="$HOME/documents"' "$f"
  grep -qx 'XDG_PICTURES_DIR="$HOME/pictures"' "$f"
  for k in DESKTOP TEMPLATES PUBLICSHARE MUSIC VIDEOS; do
    grep -qx "XDG_${k}_DIR=\"\$HOME/\"" "$f"
  done
  grep -qx 'enabled=False' "$HOME/.config/user-dirs.conf"
  for d in downloads documents pictures/screenshots pictures/wallpapers; do
    [ -d "$HOME/$d" ]
  done
}

@test "no capitalized standard folder is named anywhere in dots" {
  cd "$REPO_ROOT"
  ! git ls-files -z -- . ':!docs' | xargs -0 grep -nE '(~|HOME)/(Pictures|Downloads|Documents|Desktop|Music|Videos|Templates|Public)\b' 
}

@test "defaults opens images in imv and pdfs in zathura, and keeps other defaults" {
  mkdir -p "$HOME/.config"
  printf '[Default Applications]\ntext/html=zen.desktop\napplication/pdf=old.desktop\n' > "$HOME/.config/mimeapps.list"
  run "$REPO_ROOT/install.sh" --only defaults --yes
  [ "$status" -eq 0 ]
  f="$HOME/.config/mimeapps.list"
  grep -qx 'text/html=zen.desktop' "$f"
  grep -qx 'application/pdf=org.pwmt.zathura.desktop' "$f"
  [ "$(grep -c '^application/pdf=' "$f")" -eq 1 ]
  for t in png jpeg webp gif bmp; do
    grep -qx "image/$t=imv.desktop" "$f"
  done
  grep -qx imv "$REPO_ROOT/packages/pacman.txt"
}

@test "network hands dns to systemd-resolved and keeps databases and mpd on this machine" {
  stub="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub"
  for p in NetworkManager resolvectl mariadbd mpd; do
    printf '#!/bin/sh\nexit 0\n' > "$stub/$p"
    chmod +x "$stub/$p"
  done
  PATH="$stub:$PATH" DOTS_DISTRO=arch run "$REPO_ROOT/install.sh" --dry-run --yes --only network
  [ "$status" -eq 0 ]
  [[ "$output" == *"write /etc/NetworkManager/conf.d/dns.conf"* ]]
  [[ "$output" == *"write /etc/systemd/resolved.conf.d/dots.conf"* ]]
  [[ "$output" == *"write /etc/my.cnf.d/local-only.cnf"* ]]
  [[ "$output" == *"write /etc/systemd/system/mpd.socket.d/local-only.conf"* ]]
}

@test "network leaves mariadb and mpd alone when they are not installed" {
  stub="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$stub"
  for p in bash dirname readlink cat printf grep sed sort uname id mkdir systemctl pacman; do
    real="$(command -v "$p" 2>/dev/null)" && ln -sf "$real" "$stub/$p"
  done
  PATH="$stub" DOTS_DISTRO=arch run "$REPO_ROOT/install.sh" --dry-run --yes --only network
  [ "$status" -eq 0 ]
  [[ "$output" != *"local-only"* ]]
  [[ "$output" != *"dns.conf"* ]]
}

@test "network does nothing on void" {
  DOTS_DISTRO=void run "$REPO_ROOT/install.sh" --dry-run --yes --only network
  [ "$status" -eq 0 ]
  [[ "$output" == *"no systemd-resolved here"* ]]
  [[ "$output" != *"write"* ]]
}

@test "touchpad writes an X rule that turns tap to click on for every touchpad, whenever X adds it" {
  run "$REPO_ROOT/install.sh" --dry-run --yes --only touchpad
  [ "$status" -eq 0 ]
  [[ "$output" == *"write /etc/X11/xorg.conf.d/30-touchpad.conf"* ]]
  body=$(sed -n '/^step_touchpad()/,/^}/p' "$REPO_ROOT/install.sh")
  [[ "$body" == *'MatchIsTouchpad "on"'* ]]
  [[ "$body" == *'Driver "libinput"'* ]]
  [[ "$body" == *'Option "Tapping" "on"'* ]]
}

@test "the X session no longer sets tapping itself, since a udev reload or a resume would undo it" {
  grep -q "Tapping" "$REPO_ROOT/home/xinitrc" && return 1
  true
}
