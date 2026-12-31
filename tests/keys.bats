#!/usr/bin/env bats

load test_helper

setup() {
  setup_repo_root
  REAL_SUCKLESS="$(dirname "$REPO_ROOT")/suckless"
  setup_fake_home
  export SUCKLESS_DIR="$BATS_TEST_TMPDIR/suckless"
  mkdir -p "$SUCKLESS_DIR/dwm"
  cat > "$SUCKLESS_DIR/dwm/config.def.h" <<'EOF'
static const char *tags[] = { "1", "2", "3", "4" };
static const Layout layouts[] = {
	{ "[]=",      tile },
	{ "><>",      NULL },
	{ "[M]",      monocle },
};
#define MODKEY Mod4Mask
static const Key keys[] = {
	{ MODKEY,                       XK_p,      spawn,          {.v = dmenucmd } },
	{ MODKEY|ShiftMask,             XK_Return, spawn,          {.v = termcmd } },
	{ MODKEY|ControlMask,           XK_Return, spawn,          {.v = floattermcmd } },
	{ MODKEY|ControlMask,           XK_w,      spawnfloat,     {.v = webcmd } },
	{ MODKEY,                       XK_n,      spawn,          {.v = notecmd } },
	{ MODKEY|ShiftMask,             XK_n,      spawn,          {.v = noterestorecmd } },
	{ MODKEY|ControlMask,           XK_n,      spawn,          {.v = notepickcmd } },
	{ MODKEY|ShiftMask,             XK_p,      togglesticky,   {0} },
	{ MODKEY,                       XK_j,      focusstack,     {.i = +1 } },
	{ MODKEY,                       XK_h,      setmfact,       {.f = -0.05} },
	{ MODKEY,                       XK_m,      setlayout,      {.v = &layouts[2]} },
	{ MODKEY,                       XK_comma,  focusmon,       {.i = -1 } },
	TAGKEYS(                        XK_1,                      0)
	TAGKEYS(                        XK_2,                      1)
	TAGKEYS(                        XK_3,                      2)
	TAGKEYS(                        XK_4,                      3)
	TAGKEYS(                        XK_5,                      4)
	{ MODKEY|ControlMask|ShiftMask, XK_q,      quit,           {1} },
};
EOF
}

teardown() { teardown_fake_home; }

key() { "$REPO_ROOT/bin/keys" | awk -v k="$1" 'BEGIN { FS = "  +" } $1 == k { print $2 }'; }

@test "dwm keys are named and described in words" {
  [ "$(key 'super p')" = "launcher" ]
  [ "$(key 'super shift return')" = "terminal" ]
  [ "$(key 'super ctrl return')" = "floating terminal" ]
  [ "$(key 'super ctrl w')" = "floating firefox, this one window" ]
  [ "$(key 'super j')" = "focus the next window" ]
  [ "$(key 'super h')" = "shrink the master area" ]
  [ "$(key 'super m')" = "monocle layout [M]" ]
  [ "$(key 'super ,')" = "focus the previous monitor" ]
  [ "$(key 'super ctrl shift q')" = "restart dwm" ]
}

@test "note and pin keys are described" {
  [ "$(key 'super n')" = "new sticky note" ]
  [ "$(key 'super shift n')" = "bring back closed notes" ]
  [ "$(key 'super ctrl n')" = "pick a saved note" ]
  [ "$(key 'super shift p')" = "pin the window to every tag, or unpin it" ]
}

@test "tag keys collapse to one line per action, only up to the real tags" {
  [ "$(key 'super 1..4')" = "switch to a tag" ]
  [ "$(key 'super shift 1..4')" = "move the window to a tag" ]
  ! "$REPO_ROOT/bin/keys" | grep -q 'super 5'
}

@test "sxhkd keys come with their comment or their command" {
  [ "$(key 'super c')" = "pick a color anywhere on screen; its hex goes to the clipboard" ]
  [ "$(key 'super shift x')" = "xkill" ]
  [ "$(key 'super /')" = "ayn-bar" ]
  [ "$(key 'super f1')" = "keys --menu" ]
  [ "$(key 'super =')" = "pactl set-sink-volume @DEFAULT_SINK@ +5%" ]
  [ "$(key 'super -')" = "pactl set-sink-volume @DEFAULT_SINK@ -5%" ]
}

@test "the keyboard switch from xinitrc is listed" {
  [ "$(key 'alt shift')" = "switch keyboard language: us, ara" ]
}

@test "the real dwm config has no binding left undescribed" {
  [ -f "$REAL_SUCKLESS/dwm/config.def.h" ] || skip "no suckless checkout"
  SUCKLESS_DIR="$REAL_SUCKLESS" run "$REPO_ROOT/bin/keys"
  [ "$status" -eq 0 ]
  [[ "$output" != *"{"* && "$output" != *"XK_"* && "$output" != *"Mask"* ]]
}

@test "every key on the home page exists" {
  local dt k left out
  [ -f "$REAL_SUCKLESS/dwm/config.def.h" ] || skip "no suckless checkout"
  out="$(SUCKLESS_DIR="$REAL_SUCKLESS" "$REPO_ROOT/bin/keys" | awk 'BEGIN { FS = "  +" } { print $1 }')"
  while read -r dt; do
    if [[ "$dt" == *" / "* ]]; then
      left="${dt%% / *}"
      set -- "$left" "${left% *} ${dt##* / }"
    else
      set -- "$dt"
    fi
    for k in "$@"; do
      grep -qxF "$k" <<<"$out" || { echo "not a key: $k"; return 1; }
    done
  done < <(sed -n '/class="list keys"/,/<\/dl>/p' "$REPO_ROOT/index.html" | sed -n 's#.*<dt>\(.*\)</dt>.*#\1#p')
}

@test "no sxhkd key is bound twice" {
  dup=$(grep -E '^[a-z]' "$REPO_ROOT/config/sxhkd/sxhkdrc" | sort | uniq -d)
  [ -z "$dup" ] || { echo "bound twice: $dup"; return 1; }
}
