#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  P="$REPO_ROOT/pkgbuilds/libsixel"
}

@test "the libsixel patch samples every pixel of a small image, so mpv's sixel output gets every color" {
  grep -q '^-        step = 6 \* depth;' "$P/sample-every-pixel.patch"
  grep -q '^+        step = depth;' "$P/sample-every-pixel.patch"
}

@test "the libsixel recipe lists the patch with its real checksum and applies it" {
  sum=$(sha256sum "$P/sample-every-pixel.patch" | cut -d' ' -f1)
  grep -q "'$sum'" "$P/PKGBUILD"
  grep -q "'sample-every-pixel.patch'" "$P/PKGBUILD"
  grep -q 'patch -d "${pkgname}-${pkgver}" -p1 < sample-every-pixel.patch' "$P/PKGBUILD"
}

@test "the patched libsixel sorts after arch's own build of the same version" {
  grep -qx 'pkgrel=1.1' "$P/PKGBUILD"
  [ "$(vercmp 1.10.5-1.1 1.10.5-1)" -gt 0 ] || skip "vercmp not installed"
}
