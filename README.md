# area-screenshot

macOS-style screenshots for KDE Plasma on X11. Press a shortcut, drag a box, and
a small thumbnail slides into the corner. No menus, toolbar or tray icon.

![Dragging a box takes a screenshot and a thumbnail slides in; then Space picks a whole window](images/demo.gif)

## Shortcuts

| Keys | Result |
|---|---|
| **Meta + Shift + 4** | Screenshot an area, save to the Desktop |
| **Meta + Shift + 3** | Screenshot the whole screen, save to the Desktop |
| Add **Ctrl** to either | Copy to the clipboard instead |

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

Press **Meta + Shift + 4**, then **Space**, then click a window. Anything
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
AREA_KEY='Meta+F4' AREA_CLIP_KEY='Meta+Ctrl+F4' FULL_KEY='Meta+F3' FULL_CLIP_KEY='Meta+Ctrl+F3' ./install.sh
```

To remove everything: `./install.sh --uninstall`

## Other X11 desktops

The script itself doesn't depend on KDE. Bind `area-screenshot` to any key you
like, with `--full` for the whole screen and `--clipboard` to copy. This is
untested outside KDE.

## License

MIT
