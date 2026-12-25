# Installation guide

It takes about two minutes. Everything goes into your home folder, so the
installer needs no password.

## 1. Check that it will work

You need **KDE Plasma 6 on X11**. Run this:

```sh
echo "$XDG_SESSION_TYPE"; plasmashell --version
```

It should print `x11` and a version from 6.0 to 6.7.

- **It prints `wayland`:** log out and choose **Plasma (X11)** on the login
  screen, usually in a corner menu. If it isn't there, install the X11 session
  from the table below.
- **You have Plasma 6.8 or newer:** this tool doesn't work there. KDE removed the
  X11 session in 6.8, and Wayland doesn't allow the way it captures the screen.

> **Before a big system update:** moving to Plasma 6.8 removes the X11 session,
> and this tool stops working with it.

## 2. Install the packages

| Package | Needed for |
|---|---|
| PySide6 | everything |
| ffmpeg | recording the screen |
| Milou | Spotlight |

**Arch, Manjaro, EndeavourOS**

```sh
sudo pacman -S --needed git pyside6 ffmpeg milou
```

**Fedora**

```sh
sudo dnf install git python3-pyside6 ffmpeg-free plasma-milou
```

The X11 session is `plasma-workspace-x11`.

**Debian 13, Ubuntu**

```sh
sudo apt install git ffmpeg milou python3-pyside6.qtwidgets python3-pyside6.qtquick \
    python3-pyside6.qtqml python3-pyside6.qtdbus python3-pyside6.qtnetwork
```

On Ubuntu the X11 session is `plasma-session-x11`.

Only Arch has been tested. On other systems package names can change between
versions, so if one isn't found, search for its name with your package manager.

## 3. Install the tool

```sh
git clone https://github.com/takeshicamilo/area-screenshot.git
cd area-screenshot
./install.sh
```

The installer lists every shortcut it sets. They work right away, without logging
out.

## 4. Try it

**Win** is the Windows key, or **Command ⌘** on a Mac keyboard.

1. Press **Win + Shift + 4** and drag a box. A thumbnail slides in, and the
   picture is on your Desktop.
2. Press **Win + Shift + 5**. The toolbar appears. Pick one of the two record
   buttons and press **Record**.
3. Press **Win + Shift + 5** again to stop. The video is on your Desktop.
4. Press **Win + Space** and type the name of an app, then **Enter**.

## Options

Choose your own keys, or leave parts out, by putting settings before the command:

```sh
SPOTLIGHT=no ./install.sh               # screenshots and recording only
WINDOWS_KEYS=no ./install.sh            # leave PrtSc, Win+Shift+S and Win+Shift+R alone
SPOTLIGHT_KEY='Meta+Space' ./install.sh # give Alt+Space back to KRunner
AREA_KEY='Meta+F4, F9' ./install.sh     # several keys for one action
```

The key settings are `AREA_KEY`, `AREA_CLIP_KEY`, `FULL_KEY`, `FULL_CLIP_KEY`,
`TOOLBAR_KEY` and `SPOTLIGHT_KEY`. Settings aren't remembered, so repeat them when
you update. You can also change the keys later in **System Settings → Shortcuts**.

**Not a US keyboard?** KDE on X11 sees **Shift + 3, 4 and 5** as the symbols on
those keys, which are `#`, `$` and `%` on a US layout. On another layout, set the
keys yourself in System Settings.

## Update

```sh
cd area-screenshot
git pull
./install.sh
```

## Uninstall

```sh
./install.sh --uninstall
```

Spectacle and KRunner get their keys back. Your pictures and videos stay. Toolbar
settings are in `~/.config/area-screenshot`, which you can delete.

## Troubleshooting

**A shortcut does nothing.** Look for it in System Settings → Shortcuts and check
that no other app uses the same keys. Then run the command yourself to see any
error:

```sh
~/.local/bin/area-screenshot --toolbar
~/.local/bin/spotlight
```

**"Missing PySide6", but it is installed.** The tool uses the system's Python in
`/usr/bin/python3`. PySide6 from `pip`, conda or a virtual environment isn't seen,
so install the package from step 2.

**Spotlight was left out.** Install Milou and run `./install.sh` again.

**Spotlight doesn't find my files.** It uses KDE's file index. Turn it on in
System Settings → Search → File Search, and give it a few minutes the first time.

**Spotlight doesn't convert units or currencies.** Install `kdeplasma-addons`.

**The recording has no sound.** Sound is off at first. Choose **Options → Record
sound** in the toolbar.

**A recording was cut short** by a crash or by logging out. Press
**Win + Shift + 5**: the recording is repaired and appears on the Desktop.

**The Mac keys do something odd.** Press **Backspace + Escape + Enter** to stop
keyd, then see [Mac keys](README.md#optional-mac-keys-everywhere).

Still stuck? [Open an issue](https://github.com/takeshicamilo/area-screenshot/issues)
with your distribution, the output of the two commands in step 1, and any error.
