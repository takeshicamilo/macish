# Macish

The Mac features you miss, on Linux: a Dock, macOS-style screenshots, screen
recording, Spotlight search and Command-key shortcuts for KDE Plasma, on Wayland
and X11.

![Dragging a box takes a screenshot and a thumbnail slides in; then Space picks a whole window](images/demo.gif)

**[Installation guide](INSTALL.md)** · Plasma 6.8 or newer on Wayland, or Plasma
6.0 to 6.7 on X11

## What it does

- **[The Dock](#the-dock)**, with magnification, folders that fan out, minimized
  windows and the Trash (Wayland only)
- **[Screenshots](#screenshots)** of an area, a window or the whole screen, saved
  or copied, with a thumbnail you can open or drag into another app
- **[Screen recording](#recording-the-screen)** at 60 frames per second, with sound,
  a timer and a toolbar like the one on a Mac
- **[Spotlight](#spotlight)** to find apps, files, settings and open windows, and
  to do sums
- **[Mac keys](#optional-mac-keys-everywhere)**, if you want them: ⌘ C, ⌘ V, ⌘ Q and
  the others in every app

Macish was called area-screenshot until December 2026. If you have the old version,
[updating](INSTALL.md#update) moves you to the new name.

## Shortcuts

Both macOS and Windows habits work. **Win** is the Windows key on a PC keyboard
and **Command ⌘** on a Mac keyboard; KDE calls it Meta.

| Result | macOS style | Windows style |
|---|---|---|
| Area, saved to the Desktop | **Win + Shift + 4** | |
| Area, copied to the clipboard | **Win + Ctrl + Shift + 4** | **Win + Shift + S** or **PrtSc** |
| Whole screen, saved to the Desktop | **Win + Shift + 3** | **Win + PrtSc** |
| Whole screen, copied to the clipboard | **Win + Ctrl + Shift + 3** | |
| Toolbar with screen recording | **Win + Shift + 5** | **Win + Shift + R** |
| Spotlight search | **Win + Space** | **Alt + Space** |
| Turn Dock hiding on or off | **Win + Alt + D** | |

These keys open this tool even if Spectacle or KRunner uses them too. KRunner is
still on **Alt + F2**.

## The Dock

![Icons grow under the mouse, the calculator opens, shrinks into the Dock and comes back, and a folder fans out](images/dock.gif)

It starts with the apps from Plasma's taskbar, your Downloads folder and the Trash,
and opens when you log in. It needs Wayland.

| To | Do this |
|---|---|
| Open an app, or go to its windows | Click it. A dot marks open apps |
| Open another window | Middle-click |
| See an app's windows, recent files and actions, or quit it | Right-click, or press and hold. **Alt** turns Quit into Force Quit |
| Rearrange | Drag an icon |
| Keep an open app in the Dock | Drag it to the left of the line, or right-click → **Options → Keep in Dock** |
| Add an app, a file or a folder | Drag it in from the file manager |
| Remove something | Drag it out until **Remove** appears, then let go |
| Open a file with an app | Drop the file on the app |
| Delete a file | Drop it on the Trash |
| Make the Dock bigger or smaller | Drag the line between the icons |
| Bring it to another monitor | Hold the mouse at the bottom edge of that monitor |

![The Downloads folder open as a grid above the Dock](images/dock-stack.png)

Click a folder to see what's inside, as a fan, a grid or a list. You can drag files
out of a fan or a grid, and **Ctrl**-click one to see it in the file manager.

Right-click the line and choose **Dock Settings** to move the Dock to the left or
right, hide it until you need it, change the magnification, or minimize windows with
the Genie effect. Genie is KWin's own Magic Lamp animation, so it applies to every
window.

Unread counts and download progress appear on apps that report them to the desktop.
The Dock uses about 90 MB of memory.

## Screenshots

Pictures are PNG files. With several monitors, saving the whole screen makes one
file for each, and copying it takes the monitor with the mouse.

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

Press **Win + Shift + 4**, then **Space**, then click a window. On Wayland you get
the window alone, even if something covers it. On X11, anything covering it is
captured too.

### The thumbnail

![The thumbnail in the bottom-right corner of the desktop](images/thumbnail.png)

It stays for five seconds, or as long as the mouse is over it.

- **Click** it to open the picture
- **Drag** it into another app, such as a chat or a file manager
- **Swipe it right**, with the mouse or two fingers, or right-click it, to dismiss it

The picture is already saved when the thumbnail appears, so dismissing it never
loses anything.

## Recording the screen

![The toolbar opens, Record is pressed, and the finished video slides in as a thumbnail](images/recording.gif)

Press **Win + Shift + 5** for the toolbar. From left to right it captures the
whole screen, a window or an area, and records the whole screen or an area.

![The toolbar under a selected area with handles on its edges](images/toolbar.png)

- Drag the handles to resize the area, or drag inside it to move it. The toolbar
  remembers it for next time.
- Press **Record** or **Enter** to start. A thin red frame marks the recorded area
  and isn't in the video.
- Press **Win + Shift + 5** again to stop, or click the red icon in the tray.
- **Options** has a 5 or 10 second timer, which also works for screenshots, sound
  from the microphone or the computer, and hiding the mouse pointer. It also sets
  whether the toolbar saves screenshots or copies them.

Videos are saved to the Desktop as MP4, at 60 frames per second. An NVIDIA card
does the encoding if there is one. A recording covers one screen.

If a crash or logging out cuts a recording short, the next time you open the toolbar
it is repaired and saved to the Desktop.

## Spotlight

![Searching for "mus" lists music players, sound settings and the Music folder](images/spotlight.png)

Press **Win + Space** and type. It finds apps, files, folders, settings and open
windows, and it does sums. It uses the same search engine as KRunner.

| Key | Action |
|---|---|
| **Enter** | Open the selected result |
| **↑ ↓** or **Tab** | Choose another result |
| **Ctrl + Enter** | Show the file in the file manager |
| **Ctrl + C** | Copy the result, such as the answer to a sum |
| **Esc** | Clear the text, then close |

It stays in memory to open quickly, using about 85 MB.

## Install

You need KDE Plasma 6.8 or newer on Wayland, or 6.0 to 6.7 on X11. On Arch:

```sh
sudo pacman -S --needed git pyside6 ffmpeg milou wl-clipboard gst-plugin-pipewire \
    gst-plugins-good gst-plugins-bad
git clone https://github.com/takeshicamilo/macish.git
cd macish
./install.sh
```

The [installation guide](INSTALL.md) covers Fedora, Debian and Ubuntu, choosing
your own keys, updating, uninstalling and troubleshooting.

## Optional: Mac keys everywhere

`mac-keys` makes the Windows key (or Command) work like Command on a Mac in every
app, using [keyd](https://github.com/rvaiya/keyd):

| Keys | Action |
|---|---|
| **⌘ C, V, X, Z, A, S, F, T, W…** | Copy, paste, cut, undo, select all, save, find, new tab, close tab… |
| **⌘ Q** / **⌘ M** or **⌘ H** | Close the window / minimize it |
| **⌘ Space** / **⌘ Tab** / **⌘ `` ` ``** | Spotlight / switch apps / switch windows of one app |
| **⌘ ←  →  ↑  ↓** | Start or end of the line, top or bottom of the document |
| **⌥ ←  →** / **⌥ Backspace** | Move by word / delete a word (⌥ is Alt) |
| **⌘ Backspace** | Delete to the start of the line |
| **⌘ [  ]** / **⌘ Shift [  ]** | Back and forward / previous and next tab |
| **⌘ +  −  0** | Zoom |
| **⌥ ⌘ D** | Turn Dock hiding on or off |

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

On X11 the script itself doesn't depend on KDE. Bind `macish` to any key you like,
with `--full` for the whole screen, `--clipboard` to copy, or `--toolbar`.
This is untested outside KDE. On Wayland it needs KDE's KWin.

## License

MIT
