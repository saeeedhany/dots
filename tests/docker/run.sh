#!/usr/bin/env bash
# Install dots on a clean Arch or Void container and check the result.
#   [DISTRO=void] tests/docker/run.sh [path-to-suckless-repo]
# The suckless repo is copied in and used as SUCKLESS_URL, so this tests the
# local code without needing it pushed.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../.." && pwd)"
SUCKLESS="${1:-$HOME/code/saeeedhany/suckless}"
CTX="$(mktemp -d)"
trap 'rm -rf "$CTX"' EXIT

rsync -a --exclude=.remember --exclude=.superpowers --exclude=docs "$REPO_ROOT/" "$CTX/dots/"
rsync -a "$SUCKLESS/" "$CTX/suckless/"
DISTRO="${DISTRO:-arch}"
SKIP=aur
if [[ "$DISTRO" == void ]]; then
  cp "$REPO_ROOT/tests/docker/Dockerfile.void" "$CTX/Dockerfile"
  SKIP=none
else
  cp "$REPO_ROOT/tests/docker/Dockerfile" "$CTX/"
  cp /etc/pacman.d/mirrorlist "$CTX/mirrorlist"
fi
docker build --network host -q -t "dots-clean-$DISTRO" "$CTX" >/dev/null

CACHE=()
[[ "$DISTRO" == void ]] && CACHE=(-v dots-void-xbps-cache:/var/cache/xbps)
docker run --rm --network host "${CACHE[@]}" -e SKIP="$SKIP" "dots-clean-$DISTRO" bash -c '
  set -euo pipefail
  export SUCKLESS_URL=/home/tester/suckless-src
  if [ "$SKIP" = none ]; then ./dots/install.sh --yes; else ./dots/install.sh --yes --skip "$SKIP"; fi
  ./dots/install.sh --only verify --yes
  ~/.local/bin/theme white
  for f in ~/.cache/theme/Xresources ~/pictures/wallpapers/white.png \
           ~/.config/vesktop/themes/white.theme.css ~/.config/theme; do
    [ -e "$f" ] || { echo "missing: $f"; exit 1; }
  done
  [ "$(cat ~/.config/theme)" = white ]
  echo "CLEAN MACHINE: PASS"
'
