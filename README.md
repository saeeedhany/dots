# dots

**dots** is a curated collection of configuration files and daily-use tools that power my Arch Linux (btw) environment, and install the same way on Void.

This repository reflects a systems-oriented, minimalist workflow focused on efficiency, clarity, and full control over the development environment.

## Install

On a fresh Arch or Void machine, as your normal user:

```
git clone https://github.com/saeeedhany/dots
./dots/install.sh
```

One command sets up everything: packages, the **[suckless](https://github.com/saeeedhany/suckless)** tools and **[Ayn](https://github.com/saeeedhany/ayn)** built from source, every config linked into place, wallpapers, fonts and a theme. It finishes by checking that everything landed, and tells you exactly what is missing if something did not.

Anything already on the machine is kept as `<name>.bak.<time>`, and running it again is safe.

The installer finds the distro by its package manager. On Arch it uses pacman and the AUR (`packages/pacman.txt`, `packages/aur.txt`). On Void it uses xbps (`packages/void.txt`), turns on the dbus and elogind services, sets pipewire up to start wireplumber and the pulse server, and fetches what Void does not package: 0xProto Nerd Font, marksman and the npm language servers. On Void, start X with `startx` from a tty: the session starts its own dbus and pipewire, since runit has no user session.

```
./install.sh --dry-run          show every step, change nothing
./install.sh --only links,theme run just these steps
./install.sh --skip packages    run everything else
./install.sh --theme black      start in another theme
./install.sh --all              install every package from the origin machine
```

## Two Machines

A second machine can serve as a home server, reached by its name in `~/.ssh/config` (over Tailscale it works from anywhere).

```
./install.sh --server          on the server: sshd with keys only, docker, tailscale, lid closed stays on
super r                        open a terminal on a host, in a tmux session that outlives a dropped connection
rmount <host>                  mount its home at ~/remote/<host>; rmount -u <host> unmounts
health [-w] [host]             uptime, load, memory, disk and temperature, then what needs attention:
                               failed services, a package cache over 10G, unused packages, dead links,
                               repeated kernel errors, over 100 updates, a disk over 90%; -w prints only
                               those, and the bar shows their count in red ([! 3])
git server <host>              keep this repo on the host as git/<name>.git and push every branch
backup                         snapshot home to the host; backup enable checks hourly and runs it every 20 days
backup restore <path> [date]   copy a path out of a snapshot into ~/restored/<date>/
backup pull                    copy the host's own nightly snapshots (services/snapshots) into ~/.local/share/backup/<host>; the hourly timer does it too
theme <name>                   also repaints the Glance dashboard on the host (services/glance/theme.yml; GLANCE_HOST picks another host)
```

Copies made in nvim or tmux on the server land in this machine's clipboard. The bar shows the server in the accent color, its temperature and the age of the last backup, and turns red when it is offline or the backup is over 21 days old. A screen recording shows up in red with its running time.

## Sandbox

```
sandbox                        your desktop in a window, in a home whose changes are thrown away on exit
sandbox -s 1280x720            the same, at another size
sandbox <command>              one command the same way: sandbox bash, sandbox ./install.sh
sandbox -x <command>           and let it open windows on your real screen
```

Inside, every file in your home is there, but nothing you change survives, except what you save in `~/sandbox`. The system is read only, `/tmp` is private, your running programs are hidden (so `theme` repaints only the sandbox), and the prompt starts with `sandbox`. Press ctrl+shift in the window to give it the keyboard, and again to take it back. It still shares the network, so it is for trying things safely, not for running something you do not trust.

## Included Configurations

This repository contains configuration files for the following tools:

- **[Bash](home/bashrc)**
  Shell customizations and workflow enhancements ([guide](manuals/bash.md))

- **[Neovim](config/nvim)**
  A carefully tuned editor setup focused on speed, extensibility, and keyboard-driven workflows

- **[Emacs](config/emacs)**
  Plain Emacs: built in tools first, a few packages for git, notes, web and LaTeX, and the machine's theme

- **[Tmux](config/tmux)**
  Terminal multiplexing optimized for long-running sessions and parallel tasks ([guide](manuals/tmux.md))

- **[Fontconfig](config/fontconfig)**
  Font preferences for Arabic: Noto Sans Arabic for Arabic text, Noto Sans Mono first for monospace

- **[Zathura](config/zathura)**
  A minimal, keyboard-centric document viewer

- **[Dunst](config/dunst)**
  Lightweight notification daemon

- **[sxhkd](config/sxhkd)**
  Simple X hotkey daemon for keyboard shortcuts

- **[dwmblocks](config/dwmblocks/scripts)**
  The scripts behind the status bar

The design system behind the colors is explained on [dots.saeed.cool/design](https://dots.saeed.cool/design.html), and the reasons behind each setup in the [blog](https://dots.saeed.cool/blog/).

Configs are linked, not copied: editing `~/.config/nvim` or `~/.bashrc` edits this repo.

## X Server Configuration

X-related startup and environment configuration scripts:

- **[home](home)**
  - `xinitrc`
  - `bash_profile`
  - `inputrc`

These files define session startup behavior, environment variables, and display initialization.

Anything only one machine needs goes in `~/.config/local.sh`, which `xinitrc` loads at login, or in `~/.config/local.bash`, which every shell loads. Neither is ever committed.

> [!NOTE]
> If you use **X11 (X Server)**, you will likely need the **[picom](config/picom)** configuration.

## Suckless Tools

dwm, st, dmenu and dwmblocks are built from [saeeedhany/suckless](https://github.com/saeeedhany/suckless) and installed to `~/.local/bin`, so no root is needed.

```
suckless              build and install every tool
suckless dwm          edit dwm's settings, then build, install and reload it
suckless dwm -n       build, install and reload it, without the editor
keys                  every key on this machine: dwm, sxhkd and the keyboard switch
```

slock locks the screen on lid close, suspend, after 10 idle minutes and on `super shift l`, through xss-lock, in the theme's colors. It installs setuid root, so `suckless slock` builds it and you install it once with the sudo command it prints.

`suckless` works in the suckless repo next to this one (the installer clones it there, so `~/code/saeeedhany/dots` pairs with `~/code/saeeedhany/suckless`); set `SUCKLESS_DIR` to use another folder. `keys` reads every binding from the code itself, so it never goes out of date, and `super f1` shows the same list in dmenu.

## Ayn

`super /` finds any word on the screen. [Ayn](https://github.com/saeeedhany/ayn) is cloned next to this repo, built and installed to `~/.local/bin`, and its settings are in `config/ayn`. `ayn-bar` opens it in the empty space of the dwm bar, and falls back to those settings when there is no room. Set `AYN_DIR` to use another folder, and run `./install.sh --only ayn` to update it.

## rmx

I use **[rmx](https://github.com/saeeedhany/rmx)** instead of the regular `rm`. It is a remover written in C with preview, exclusions and an optional trash. It is not part of these dots, so install it from its repo if you want it.

## Aesthetics & Visual Consistency

While functionality comes first, visual consistency still matters:

- One flat color across the whole screen. The wallpaper, the dwm bar and the terminal share the same background.
- **[Themes](themes)** that repaint everything at once: wallpaper, dwm, st, dmenu, tmux, the prompt, fzf, ls, dunst, zathura, neovim, opencode, btop, rmpc, GTK and Qt apps, GIMP, Kdenlive, OBS, Vesktop, Firefox and Zen. Terminal programs like nnn, ranger, vifm and cava follow st's colors on their own.
  - `grey` the Onyx look, cream text and a gold accent (default)
  - `gruvbox` gruvbox dark, hard
  - `black` near black and muted
  - `blue` cool dark slate
  - `white` soft warm off-white
  - `construct` phosphor greens over a layered code-rain wallpaper
  - `storm` a dimmed oil painting of a prairie storm, with the painting as its wallpaper
- A collection of curated **[Wallpapers](wallpapers)**

```
theme                 list themes, * marks the current one
theme black           switch the whole machine
theme new 2b2f2a      build a whole theme from one color and switch to it
theme new 2b2f2a moss same, with your own name
theme from sky.jpg    build a theme from a picture, and use it dimmed as the wallpaper
theme from sky.jpg dusk --dim 30
                      same, named dusk, with the wallpaper 30% darker (22% by default)
```

`theme from` takes the background from the picture's main dark color, the accent from its most vivid color and the text tint from its brightest one. The dimmed copy goes in `wallpapers/<name>.jpg`, and that theme uses it as its wallpaper.

To make one by hand, copy a file in `themes/` and change its colors. `theme` refuses a theme with a missing or malformed color and names it, and the tests refuse one whose text is hard to read.
