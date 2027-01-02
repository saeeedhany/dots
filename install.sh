#!/usr/bin/env bash
# Set up this desktop on an Arch or Void machine, or bring an existing one up to date.
#   git clone https://github.com/saeeedhany/dots && ./dots/install.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
export REPO_ROOT
# shellcheck source=lib/log.sh
. "$REPO_ROOT/lib/log.sh"
# shellcheck source=lib/link.sh
. "$REPO_ROOT/lib/link.sh"
# shellcheck source=lib/pkg.sh
. "$REPO_ROOT/lib/pkg.sh"
# shellcheck source=lib/theme.sh
. "$REPO_ROOT/lib/theme.sh"

# On a fresh machine ~/.local/bin is only added to PATH by bashrc, which has
# not run yet; theme and the linked tools live there.
export PATH="$HOME/.local/bin:$PATH"

STEPS=(check packages aur suckless lock links folders defaults touchpad wallpapers fonts theme ayn network verify)
OPTIONAL_STEPS=(server)
SERVER=0
SUCKLESS_URL="${SUCKLESS_URL:-https://github.com/saeeedhany/suckless}"
SUCKLESS_DIR="${SUCKLESS_DIR:-$(dirname "$REPO_ROOT")/suckless}"
AYN_URL="${AYN_URL:-https://github.com/saeeedhany/ayn}"
AYN_DIR="${AYN_DIR:-$(dirname "$REPO_ROOT")/ayn}"
DRY_RUN=0
YES=0
ALL=0
THEME=grey
ONLY=""
SKIP=""

usage() {
  cat <<EOF
usage: ./install.sh [options]
  --theme <name>   theme to apply (default: grey)
  --only a,b       run only these steps
  --skip a,b       run every step except these
  --all            install the full snapshot (packages/all-*.txt) instead of the curated lists
  --server         also make this machine a home server (sshd, docker, tailscale, lid, ~/git)
  --dry-run        print what would happen, change nothing
  --yes            don't ask for confirmation
steps: ${STEPS[*]}, and on request: ${OPTIONAL_STEPS[*]}
EOF
}

# ── steps ──────────────────────────────────────────────────────────────────

step_check() {
  [[ "${FAKE_EUID:-$EUID}" -ne 0 ]] || die "don't run this as root; it uses sudo where needed"
  [[ -n "$(pkg_distro)" ]] || die "neither pacman nor xbps found: this setup is for Arch or Void"
  info "distro: $(pkg_distro)"
  is_dry_run && return 0
  sudo -v || die "sudo is required"
  curl -fsI --max-time 10 https://github.com >/dev/null || die "no network"
}

step_packages() {
  local list
  list="$(pkg_curated_list)"
  if [[ "$ALL" -eq 1 ]]; then
    list="$REPO_ROOT/packages/all-native.txt"
    [[ "$(pkg_distro)" == void ]] && list="$REPO_ROOT/packages/all-void.txt"
    [[ -f "$list" ]] || die "no snapshot at $list: run ./sync.sh --apply on a $(pkg_distro) machine first"
  fi
  [[ "$(pkg_distro)" == void ]] && pkg_void_update
  pkg_install_native "$list"
  [[ "$(pkg_distro)" == void ]] && pkg_void_services
  return 0
}

step_aur() {
  if [[ "$(pkg_distro)" == void ]]; then
    info "void has no AUR: fetching what void does not package"
    pkg_void_extras
    return 0
  fi
  pkg_ensure_yay
  if [[ "$ALL" -eq 1 ]]; then
    pkg_install_aur "$REPO_ROOT/packages/all-aur.txt"
  else
    pkg_install_aur "$REPO_ROOT/packages/aur.txt"
  fi
}

repo_id() {
  local url="${1%/}"
  url="${url%.git}"
  case "$url" in
    git@*:*) url="${url#git@}"; url="${url/://}" ;;
    ssh://git@*) url="${url#ssh://git@}" ;;
    https://*) url="${url#https://}" ;;
  esac
  printf '%s\n' "$url"
}

fetch_repo() {
  local url="$1" dir="$2"
  if [[ -d "$dir/.git" ]] && [[ "$(repo_id "$(git -C "$dir" remote get-url origin 2>/dev/null)")" == "$(repo_id "$url")" ]]; then
    run_cmd "update $dir" git -C "$dir" pull --ff-only
  else
    if [[ -e "$dir" ]]; then
      run_cmd "back up $dir" mv "$dir" "$dir.bak.$(date +%s)" || return 1
    fi
    run_cmd "clone $url" git clone "$url" "$dir"
  fi
}

step_suckless() {
  fetch_repo "$SUCKLESS_URL" "$SUCKLESS_DIR"
  run_cmd "install suckless" make -C "$SUCKLESS_DIR" install
}

step_lock() {
  run_cmd "build slock" make -C "$SUCKLESS_DIR/slock"
  run_cmd "install slock setuid root, so it can check your password" sudo make -C "$SUCKLESS_DIR/slock" install
}

step_links() { link_all; }

user_dirs() {
  local k
  printf 'XDG_DOWNLOAD_DIR="$HOME/downloads"\n'
  printf 'XDG_DOCUMENTS_DIR="$HOME/documents"\n'
  printf 'XDG_PICTURES_DIR="$HOME/pictures"\n'
  for k in DESKTOP TEMPLATES PUBLICSHARE MUSIC VIDEOS; do
    printf 'XDG_%s_DIR="$HOME/"\n' "$k"
  done
}

step_folders() {
  run_cmd "mkdir ~/downloads ~/documents ~/pictures" mkdir -p "$HOME/downloads" "$HOME/documents" \
    "$HOME/pictures/screenshots" "$HOME/pictures/wallpapers" "$HOME/.config"
  is_dry_run && { printf '[dry-run] write ~/.config/user-dirs.dirs and user-dirs.conf\n'; return 0; }
  user_dirs > "$HOME/.config/user-dirs.dirs"
  printf 'enabled=False\n' > "$HOME/.config/user-dirs.conf"
}

step_defaults() {
  local f="$HOME/.config/mimeapps.list" t
  is_dry_run && { printf '[dry-run] open images in imv and pdfs in zathura\n'; return 0; }
  for t in png jpeg webp gif bmp; do
    ini_set "$f" "Default Applications" "image/$t" imv.desktop
  done
  ini_set "$f" "Default Applications" application/pdf org.pwmt.zathura.desktop
}

step_touchpad() {
  root_write /etc/X11/xorg.conf.d/30-touchpad.conf \
    $'Section "InputClass"\n\tIdentifier "touchpad"\n\tMatchIsTouchpad "on"\n\tDriver "libinput"\n\tOption "Tapping" "on"\nEndSection'
}

step_wallpapers() {
  run_cmd "mkdir ~/pictures/wallpapers" mkdir -p "$HOME/pictures/wallpapers"
  run_cmd "copy wallpapers" rsync -a --ignore-existing "$REPO_ROOT/wallpapers/" "$HOME/pictures/wallpapers/"
}

step_fonts() {
  pkg_ensure_font
  run_cmd "fc-cache" fc-cache -f
}

step_theme() { run_cmd "theme $THEME" "$REPO_ROOT/theme" "$THEME"; }

step_ayn() {
  if ! { fetch_repo "$AYN_URL" "$AYN_DIR" && run_cmd "install ayn" "$AYN_DIR/install.sh"; }; then
    warn "ayn did not install, so super / does nothing yet: try ./install.sh --only ayn again"
  fi
}

step_verify() {
  if is_dry_run; then
    printf '[dry-run] verify\n'
    return 0
  fi
  local failures=() line bin
  while read -r line; do
    failures+=("$line")
  done < <(link_check || true)
  for bin in dwm st dmenu dwmblocks slock ayn theme nvim tmux; do
    command -v "$bin" >/dev/null || failures+=("not on PATH: $bin")
  done
  fc-match '0xProto Nerd Font' 2>/dev/null | grep -q 0xProto || failures+=("font missing: 0xProto Nerd Font")
  [[ -f "$HOME/.config/theme" ]] || failures+=("no theme applied: ~/.config/theme missing")
  if [[ ${#failures[@]} -gt 0 ]]; then
    printf '\nverify failed:\n'
    printf '  %s\n' "${failures[@]}"
    exit 1
  fi
  ok "everything is in place"
}

root_write() {
  local file="$1" content="$2"
  if is_dry_run; then
    printf '[dry-run] write %s\n' "$file"
    return 0
  fi
  sudo mkdir -p "$(dirname "$file")"
  printf '%s\n' "$content" | sudo tee "$file" >/dev/null
}

enable_service() {
  if [[ "$(pkg_distro)" == void ]]; then
    [[ -e "/var/service/$1" ]] || run_cmd "enable the $1 service" sudo ln -s "/etc/sv/$1" "/var/service/$1"
  else
    run_cmd "enable the $1 service" sudo systemctl enable --now "$1"
  fi
}

step_network() {
  if [[ "$(pkg_distro)" == void ]]; then
    info "void: dns stays with dhcpcd and tailscale, no systemd-resolved here"
    return 0
  fi
  if command -v NetworkManager >/dev/null 2>&1 && command -v resolvectl >/dev/null 2>&1; then
    root_write /etc/NetworkManager/conf.d/dns.conf $'[main]\ndns=systemd-resolved'
    root_write /etc/systemd/resolved.conf.d/dots.conf $'[Resolve]\nLLMNR=no'
    run_cmd "enable systemd-resolved" sudo systemctl enable --now systemd-resolved
    [[ "$(readlink /etc/resolv.conf)" == /run/systemd/resolve/stub-resolv.conf ]] ||
      run_cmd "point /etc/resolv.conf at systemd-resolved" sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
    run_cmd "restart systemd-resolved and NetworkManager" sudo systemctl restart systemd-resolved NetworkManager
    if systemctl is-active --quiet tailscaled; then
      run_cmd "restart tailscaled so it hands dns to systemd-resolved" sudo systemctl restart tailscaled
    fi
  fi
  if command -v mariadbd >/dev/null 2>&1; then
    root_write /etc/my.cnf.d/local-only.cnf $'[mysqld]\nbind-address=127.0.0.1'
    if systemctl is-active --quiet mariadb; then
      run_cmd "restart mariadb on 127.0.0.1" sudo systemctl restart mariadb
    fi
  fi
  if command -v mpd >/dev/null 2>&1; then
    root_write /etc/systemd/system/mpd.socket.d/local-only.conf $'[Socket]\nListenStream=\nListenStream=%t/mpd/socket\nListenStream=127.0.0.1:6600'
    run_cmd "reload systemd units" sudo systemctl daemon-reload
    if systemctl is-active --quiet mpd.socket; then
      run_cmd "stop mpd" sudo systemctl stop mpd.service mpd.socket
      run_cmd "start mpd on 127.0.0.1" sudo systemctl start mpd.socket
    fi
  fi
}

step_server() {
  local sshd=sshd logind=/etc/systemd/logind.conf.d/server.conf
  [[ "$(pkg_distro)" == void ]] && logind=/etc/elogind/logind.conf.d/server.conf
  pkg_install_native "$REPO_ROOT/packages/server.txt"
  enable_service "$sshd"
  enable_service docker
  enable_service tailscaled
  id -nG "$USER" | grep -qw docker || run_cmd "add $USER to the docker group" sudo usermod -aG docker "$USER"
  if [[ -s "$HOME/.ssh/authorized_keys" ]]; then
    root_write /etc/ssh/sshd_config.d/key-only.conf $'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no'
    run_cmd "check the sshd config" sudo sshd -t
  else
    warn "no key in ~/.ssh/authorized_keys: password logins stay on; run ssh-copy-id from your machine, then this step again"
  fi
  root_write "$logind" $'[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandleLidSwitchDocked=ignore'
  if [[ "$(pkg_distro)" == void ]] && ! grep -qs 'power_save off' /etc/rc.local; then
    if is_dry_run; then
      printf '[dry-run] keep wifi awake from /etc/rc.local\n'
    else
      printf '%s\n' 'for w in /sys/class/net/*/wireless; do iw dev "$(basename "${w%/wireless}")" set power_save off; done' |
        sudo tee -a /etc/rc.local >/dev/null
    fi
  fi
  run_cmd "mkdir ~/git" mkdir -p "$HOME/git"
  tailscale status >/dev/null 2>&1 || info "join your tailnet so it is reachable away from home: sudo tailscale up"
  info "sshd and lid changes apply after: sudo sv restart sshd (void) or a reboot"
}

# ── main ───────────────────────────────────────────────────────────────────

in_list() { [[ ",$2," == *",$1,"* ]]; }

main() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --theme)   THEME="${2:?--theme needs a name}"; shift ;;
      --only)    ONLY="${2:?--only needs steps}"; shift ;;
      --skip)    SKIP="${2:?--skip needs steps}"; shift ;;
      --all)     ALL=1 ;;
      --server)  SERVER=1 ;;
      --dry-run) DRY_RUN=1 ;;
      --yes)     YES=1 ;;
      -h|--help) usage; exit 0 ;;
      *)         usage; exit 2 ;;
    esac
    shift
  done

  local s known=("${STEPS[@]}" "${OPTIONAL_STEPS[@]}")
  for s in ${ONLY//,/ } ${SKIP//,/ }; do
    in_list "$s" "$(IFS=,; echo "${known[*]}")" || { usage; die "unknown step: $s"; }
  done

  local run=() all=("${STEPS[@]}")
  [[ "$SERVER" -eq 1 || ",$ONLY," == *,server,* ]] && all+=(server)
  for s in "${all[@]}"; do
    [[ -n "$ONLY" ]] && ! in_list "$s" "$ONLY" && continue
    [[ -n "$SKIP" ]] && in_list "$s" "$SKIP" && continue
    run+=("$s")
  done

  info "steps: ${run[*]}"
  if [[ "$YES" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
    printf 'continue? [y/N] '
    local answer
    read -r answer
    [[ "$answer" =~ ^[Yy]$ ]] || { info "aborted"; exit 0; }
  fi

  for s in "${run[@]}"; do
    printf '\n== %s\n' "$s"
    "step_$s"
  done
  printf '\n'
  ok "done"
}

main "$@"
