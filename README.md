# area-screenshot

macOS-style screenshots for KDE Plasma on X11. Press a shortcut, drag a box, and
a small thumbnail slides into the corner. No menus, toolbar or tray icon.

![Dragging a box takes a screenshot and a thumbnail slides in; then Space picks a whole window](images/demo.gif)

## Shortcuts

Both macOS and Windows habits work. **Win** is the Windows key on a PC keyboard
and **Command ⌘** on a Mac keyboard; KDE calls it Meta.

| Result | macOS style | Windows style |
|---|---|---|
| Area, saved to the Desktop | **Win + Shift + 4** | |
| Area, copied to the clipboard | **Win + Ctrl + Shift + 4** | **Win + Shift + S** or **PrtSc** |
| Whole screen, saved to the Desktop | **Win + Shift + 3** | **Win + PrtSc** |
| Whole screen, copied to the clipboard | **Win + Ctrl + Shift + 3** | |

If you have Spectacle, the Windows-style keys open this tool instead of it.

### Selecting an area

![A selection box over a file manager, with a crosshair showing its size](images/selecting.png)

Drag a box and release the mouse to take the screenshot. While dragging:

- hold **Space** to move the box
- hold **Shift** to change only its width or height
- hold **Alt** to resize it from the center
- hold **Ctrl** as you release to copy instead of save

**Esc** or right-click cancels.

### Capturing a window

![A window highlighted in blue under a camera cursor](images/window.png)

Press **Win + Shift + 4**, then **Space**, then click a window. Anything
covering the window is captured too.

### The thumbnail

![The thumbnail in the bottom-right corner of the desktop](images/thumbnail.png)

It stays for five seconds, or as long as the mouse is over it.

- **Click** it to open the picture
- **Drag** it into another app, such as a chat or a file manager
- **Swipe it right**, or right-click it, to dismiss it

The picture is already saved when the thumbnail appears, so dismissing it never
loses anything.

## Requirements

- KDE Plasma 6 on **X11** (Wayland is not supported)
- Python 3 and PySide6 (Arch: `sudo pacman -S pyside6`)

## Install

```sh
git clone https://github.com/takeshicamilo/area-screenshot.git
cd area-screenshot
./install.sh
```

It copies the script to `~/.local/bin` and sets up the shortcuts. Run it again
after `git pull` to update.

The default keys assume a US keyboard layout, where KDE sees Shift+3 as `#` and
Shift+4 as `$`. You can change them in System Settings → Shortcuts, or when
installing:

```sh
WINDOWS_KEYS=no ./install.sh            # only the macOS-style keys
AREA_KEY='Meta+F4, F9' ./install.sh     # your own; also AREA_CLIP_KEY, FULL_KEY, FULL_CLIP_KEY
```

To remove everything: `./install.sh --uninstall`

## Optional: Mac keys everywhere

`mac-keys` makes the Windows key (or Command) work like Command on a Mac in every
app, using [keyd](https://github.com/rvaiya/keyd):

| Keys | Action |
|---|---|
| **⌘ C, V, X, Z, A, S, F, T, W…** | Copy, paste, cut, undo, select all, save, find, new tab, close tab… |
| **⌘ Q** / **⌘ M** or **⌘ H** | Close the window / minimize it |
| **⌘ Space** / **⌘ Tab** / **⌘ `` ` ``** | Search / switch apps / switch windows of one app |
| **⌘ ←  →  ↑  ↓** | Start or end of the line, top or bottom of the document |
| **⌥ ←  →** / **⌥ Backspace** | Move by word / delete a word (⌥ is Alt) |
| **⌘ Backspace** | Delete to the start of the line |
| **⌘ [  ]** / **⌘ Shift [  ]** | Back and forward / previous and next tab |
| **⌘ +  −  0** | Zoom |

In Konsole, Yakuake and kitty, ⌘ C copies and Ctrl + C still interrupts.

```sh
sudo pacman -S keyd python-dbus python-gobject    # Arch
./mac-keys/install.sh
```

It asks for your password, because keyd is a system service and the change applies
to every user. An existing keyd configuration is backed up, and
`./mac-keys/install.sh --uninstall` restores it. If the keyboard ever misbehaves,
press **Backspace + Escape + Enter** to stop keyd.

With Mac keys on, **Win + Shift + S** is Save As, like on a Mac. Use **PrtSc** or
**Win + Shift + 4** for screenshots.

## Other X11 desktops

The script itself doesn't depend on KDE. Bind `area-screenshot` to any key you
like, with `--full` for the whole screen and `--clipboard` to copy. This is
untested outside KDE.

## License

MIT
