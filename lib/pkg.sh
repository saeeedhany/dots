#!/usr/bin/env bash
# Package installation. Sourced after lib/log.sh.

# pkg_list <file>: package names without comments or blank lines
pkg_list() {
  sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$1" | grep -v '^$' || true
}

pkg_distro() {
  if [[ -n "${DOTS_DISTRO:-}" ]]; then
    printf '%s\n' "$DOTS_DISTRO"
  elif command -v xbps-install >/dev/null; then
    printf 'void\n'
  elif command -v pacman >/dev/null; then
    printf 'arch\n'
  fi
}

pkg_curated_list() {
  case "$(pkg_distro)" in
    void) printf '%s\n' "$REPO_ROOT/packages/void.txt" ;;
    *)    printf '%s\n' "$REPO_ROOT/packages/pacman.txt" ;;
  esac
}

pkg_install_native() {
  local pkgs
  mapfile -t pkgs < <(pkg_list "$1")
  [[ ${#pkgs[@]} -gt 0 ]] || return 0
  case "$(pkg_distro)" in
    void)
      local missing=() p
      for p in "${pkgs[@]}"; do
        xbps-query "$p" >/dev/null 2>&1 || missing+=("$p")
      done
      [[ ${#missing[@]} -gt 0 ]] || return 0
      run_cmd "xbps-install -S ${missing[*]}" sudo xbps-install -Sy "${missing[@]}"
      ;;
    *)    run_cmd "pacman -S ${pkgs[*]}" sudo pacman -S --needed --noconfirm "${pkgs[@]}" ;;
  esac
}

pkg_ensure_yay() {
  command -v yay >/dev/null && return 0
  local dir
  dir="$(mktemp -d)"
  run_cmd "build yay from the AUR" bash -c \
    "git clone --depth=1 https://aur.archlinux.org/yay-bin.git '$dir/yay' && cd '$dir/yay' && makepkg -si --noconfirm"
  rm -rf "$dir"
}

pkg_install_aur() {
  local pkgs
  mapfile -t pkgs < <(pkg_list "$1")
  [[ ${#pkgs[@]} -gt 0 ]] || return 0
  run_cmd "yay -S ${pkgs[*]}" yay -S --needed --noconfirm "${pkgs[@]}"
}

pkg_void_update() {
  run_cmd "update xbps" sudo xbps-install -Syu xbps
  run_cmd "update the system" sudo xbps-install -Syu
}

pkg_void_services() {
  local s conf
  for s in dbus elogind polkitd; do
    [[ -d "/var/service" && ! -e "/var/service/$s" ]] || continue
    run_cmd "enable the $s service" sudo ln -s "/etc/sv/$s" "/var/service/$s"
  done
  if [[ -e /var/service/dbus ]]; then
    run_cmd "reload dbus so polkit may claim its name" sudo sv reload dbus
  fi
  run_cmd "mkdir /etc/pipewire/pipewire.conf.d" sudo mkdir -p "/etc/pipewire/pipewire.conf.d"
  for conf in wireplumber/10-wireplumber.conf pipewire/20-pipewire-pulse.conf; do
    [[ -e "/etc/pipewire/pipewire.conf.d/${conf#*/}" ]] && continue
    run_cmd "pipewire starts ${conf%%/*}" \
      sudo ln -s "/usr/share/examples/$conf" "/etc/pipewire/pipewire.conf.d/${conf#*/}"
  done
}

pkg_void_extras() {
  local bin="$HOME/.local/bin" arch
  case "$(uname -m)" in
    aarch64) arch=arm64 ;;
    *)       arch=x64 ;;
  esac
  run_cmd "mkdir ~/.local/bin" mkdir -p "$bin"
  run_cmd "npm language servers into ~/.local" npm install -g --prefix "$HOME/.local" \
    typescript typescript-language-server vscode-langservers-extracted prettier
  if ! command -v marksman >/dev/null; then
    run_cmd "download marksman" curl -fsSL -o "$bin/marksman" \
      "https://github.com/artempyanykh/marksman/releases/latest/download/marksman-linux-$arch"
    run_cmd "chmod marksman" chmod +x "$bin/marksman"
  fi
}

pkg_ensure_font() {
  local dir="$HOME/.local/share/fonts/0xProto" tmp
  fc-list : family 2>/dev/null | grep -q '0xProto Nerd Font' && return 0
  if is_dry_run; then
    printf '[dry-run] download 0xProto Nerd Font into %s\n' "$dir"
    return 0
  fi
  tmp="$(mktemp -d)"
  mkdir -p "$dir"
  curl -fsSL -o "$tmp/0xProto.tar.xz" \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/0xProto.tar.xz
  tar -xJf "$tmp/0xProto.tar.xz" -C "$dir"
  rm -rf "$tmp"
}
