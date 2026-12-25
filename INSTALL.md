# Installing Macish

It takes about two minutes. Everything goes into your home folder, so the
installer needs no password.

## 1. Check that it will work

Run this:

```sh
echo "$XDG_SESSION_TYPE"; plasmashell --version
```

| It prints | Does it work? |
|---|---|
| `wayland` and 6.8 or newer | Yes |
| `x11` and 6.0 to 6.7 | Yes, except the Dock |
| `wayland` and 6.7 or older | Update to Plasma 6.8, or log out and choose **Plasma (X11)** on the login screen |

> **Moving from X11 to Plasma 6.8?** That update removes the X11 session. Run
> `git pull` and `./install.sh` before or after it, and install the Wayland
> packages below. Your shortcuts carry over.

## 2. Install the packages

| Package | Needed for |
|---|---|
| PySide6 | everything |
| ffmpeg | recording the screen |
| Milou | Spotlight |
| wl-clipboard | copying pictures, on Wayland |
| GStreamer with its PipeWire, good and bad plugins | recording the screen, on Wayland |

**Arch, Manjaro, EndeavourOS**

```sh
sudo pacman -S --needed git pyside6 ffmpeg milou wl-clipboard gst-plugin-pipewire \
    gst-plugins-good gst-plugins-bad
```

**Fedora**

```sh
sudo dnf install git python3-pyside6 ffmpeg-free plasma-milou wl-clipboard \
    pipewire-gstreamer gstreamer1-plugins-good gstreamer1-plugins-bad-free \
    gstreamer1-plugin-openh264
```

**Debian 13, Ubuntu**

```sh
sudo apt install git ffmpeg milou python3-pyside6.qtwidgets python3-pyside6.qtquick \
    python3-pyside6.qtqml python3-pyside6.qtdbus python3-pyside6.qtnetwork \
    wl-clipboard gstreamer1.0-tools gstreamer1.0-pipewire gstreamer1.0-plugins-good \
    gstreamer1.0-plugins-bad gstreamer1.0-plugins-ugly
```

Only Arch has been tested. On other systems package names can change between
versions, so if one isn't found, search for its name with your package manager.

## 3. Install the tool

```sh
git clone https://github.com/takeshicamilo/macish.git
cd macish
./install.sh
```

The installer lists every shortcut it sets. On X11 they all work right away. On
Wayland, keys that another program was using, such as PrtSc and Alt + Space, change
over the next time you log in.

## 4. Try it

**Win** is the Windows key, or **Command ⌘** on a Mac keyboard.

1. Press **Win + Shift + 4** and drag a box. A thumbnail slides in, and the
   picture is on your Desktop.
2. Press **Win + Shift + 5**. The toolbar appears. Pick one of the two record
   buttons and press **Record**.
3. Press **Win + Shift + 5** again to stop. The video is on your Desktop.
4. Press **Win + Space** and type the name of an app, then **Enter**.
5. Move the mouse over the Dock at the bottom of the screen, and click an app.

**Is there a Plasma panel at the bottom?** The two would share that edge. To give it
to the Dock, right-click the panel, choose **Show Panel Configuration**, and move the
panel to the top or remove it.

## Options

Choose your own keys, or leave parts out, by putting settings before the command:

```sh
DOCK=no ./install.sh                    # leave out the Dock
SPOTLIGHT=no ./install.sh               # leave out Spotlight
WINDOWS_KEYS=no ./install.sh            # leave PrtSc, Win+Shift+S and Win+Shift+R alone
SPOTLIGHT_KEY='Meta+Space' ./install.sh # give Alt+Space back to KRunner
AREA_KEY='Meta+F4, F9' ./install.sh     # several keys for one action
```

The key settings are `AREA_KEY`, `AREA_CLIP_KEY`, `FULL_KEY`, `FULL_CLIP_KEY`,
`TOOLBAR_KEY`, `SPOTLIGHT_KEY` and `DOCK_KEY`. Settings aren't remembered, so repeat them when
you update. You can also change the keys later in **System Settings → Shortcuts**.

**Not a US keyboard?** KDE sees **Shift + 3, 4 and 5** as the symbols on
those keys, which are `#`, `$` and `%` on a US layout. On another layout, set the
keys yourself in System Settings.

## Update

```sh
cd macish
git pull
./install.sh
```

If you use the [Mac keys](README.md#optional-mac-keys-everywhere), run
`./mac-keys/install.sh` again too.

**Coming from area-screenshot?** That is this tool's old name. Your folder is still
called `area-screenshot`, so use that in the first command. The installer removes the
old version and keeps your toolbar settings.

## Uninstall

```sh
./install.sh --uninstall
```

Spectacle and KRunner get their keys back at once. Your pictures and videos stay. The
settings of the toolbar and the Dock are in `~/.config/macish`, which you can delete.

If you chose the Genie effect, choose **Scale Effect** in the Dock's settings before
uninstalling, because KWin keeps it.

## Troubleshooting

**A shortcut still opens the old program.** On Wayland, log out and in once after
installing.

**A shortcut does nothing.** Look for it in System Settings → Shortcuts and check
that no other app uses the same keys. Then run the command yourself to see any
error:

```sh
~/.local/bin/macish --toolbar
~/.local/bin/spotlight
~/.local/bin/dock
```

**"Missing PySide6", but it is installed.** The tool uses the system's Python in
`/usr/bin/python3`. PySide6 from `pip`, conda or a virtual environment isn't seen,
so install the package from step 2.

**Spotlight was left out.** Install Milou and run `./install.sh` again.

**Spotlight doesn't find my files.** It uses KDE's file index. Turn it on in
System Settings → Search → File Search, and give it a few minutes the first time.

**Spotlight doesn't convert units or currencies.** Install `kdeplasma-addons`.

**The Dock was left out.** It needs Wayland, Plasma 6.8 or newer, and all the PySide6
packages from step 2. Install them and run `./install.sh` again.

**The Dock is gone.** It may be hidden: hold the mouse at the bottom edge, or press
**Win + Alt + D**. If it isn't running, start it with `~/.local/bin/dock`. To close
it until the next login, run `~/.local/bin/dock --quit`.

**"Install ffmpeg and gst-plugin-pipewire", but they are installed.** No video
encoder was found. Install the good and bad GStreamer plugins from step 2, and on
Debian or Ubuntu the ugly ones.

**The recording has no sound.** Sound is off at first. Choose **Options → Record
sound** in the toolbar.

**A recording was cut short** by a crash or by logging out. Press
**Win + Shift + 5**: the recording is repaired and appears on the Desktop.

**The Mac keys do something odd.** Press **Backspace + Escape + Enter** to stop
keyd, then see [Mac keys](README.md#optional-mac-keys-everywhere).

Still stuck? [Open an issue](https://github.com/takeshicamilo/macish/issues)
with your distribution, the output of the two commands in step 1, and any error.
