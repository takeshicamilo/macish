# area-screenshot

macOS-style area screenshots for KDE Plasma on X11. Just a shortcut and a
selection box: no menus, toolbar, tray icon or notifications.

| Keys | Result |
|---|---|
| **Meta + Shift + 4** | Save to the Desktop |
| **Meta + Ctrl + Shift + 4** | Copy to the clipboard |

Drag a box and release the mouse to take the screenshot. Hold **Ctrl** while
releasing to copy instead of save. **Esc** or right-click cancels.

**While dragging:** everything outside the box is dimmed.

![Dragging a selection box over a window while the rest of the screen is dimmed](images/selecting.png)

**The result:** only what was inside the box.

![The saved screenshot, containing just the selected area](images/result.png)

## Requirements

- KDE Plasma 6 on **X11** (Wayland is not supported)
- Python 3 and PySide6 (Arch: `sudo pacman -S pyside6`)

## Install

Clone it and run the installer:

```sh
git clone https://github.com/takeshicamilo/area-screenshot.git
cd area-screenshot
./install.sh
```

It copies the script to `~/.local/bin` and sets up both shortcuts. The default
keys assume a US keyboard layout, where KDE sees Shift+4 as `$`. To use others:

```sh
SAVE_KEY='Meta+F4' CLIP_KEY='Meta+Ctrl+F4' ./install.sh
```

You can also change them later in System Settings → Shortcuts.

To remove everything: `./install.sh --uninstall`

## Other X11 desktops

The script itself doesn't depend on KDE. Bind `area-screenshot` and
`area-screenshot --clipboard` to any keys you like. This is untested outside KDE.

## License

MIT
