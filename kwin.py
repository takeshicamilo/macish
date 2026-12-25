"""What the tools need from KWin on Wayland (Plasma 6.8 or newer)."""
import ctypes, json, os, socket, struct

import shiboken6
from PySide6.QtCore import SIGNAL, SLOT, ClassInfo, QEventLoop, QObject, QRect, QTimer, Slot
from PySide6.QtDBus import QDBusConnection, QDBusError, QDBusMessage, QDBusUnixFileDescriptor
from PySide6.QtGui import QGuiApplication, QImage, QPixmap

TOP, BOTTOM, LEFT, RIGHT = 1, 2, 4, 8
RUNTIME = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
WINDOWS_SCRIPT = """
const shown = workspace.stackingOrder.filter(w => !w.minimized && !w.hidden && !w.desktopWindow && !w.dock && !w.onScreenDisplay
    && (w.onAllDesktops || w.desktops.includes(workspace.currentDesktop)));
callDBus("%s", "/windows", "macish.windows", "answer", JSON.stringify(shown.reverse().map(w =>
    [w.frameGeometry.x, w.frameGeometry.y, w.frameGeometry.width, w.frameGeometry.height, String(w.internalId)])));
"""


class Unsupported(Exception):
    pass


# ---------------------------------------------------------------- placing windows

_kept = []              # texts that Qt keeps pointing at


def _text(s):
    """A QString for a C++ call."""
    data = ctypes.create_string_buffer(s.encode("utf-16-le") + b"\0\0")
    q = (ctypes.c_size_t * 3)(0, ctypes.addressof(data), len(s))
    _kept.extend((data, q))
    return q


def _pointer(obj):
    return ctypes.c_void_p(shiboken6.getCppPointer(obj)[0])


def layer(window, anchors=0, margins=(0, 0, 0, 0), keyboard=0, over_panels=True, reserve=0, panel=False):
    """Pin a window that isn't shown yet to the screen, above the others.

    LayerShellQt has no Python bindings, so its C++ functions are called directly.
    margins: left, top, right, bottom. keyboard: 0 never, 1 always, 2 when clicked or opened.
    reserve: how much of the screen maximized windows leave free. panel: stay below full-screen windows.
    """
    try:
        lib = ctypes.CDLL("libLayerShellQtInterface.so.6")
    except OSError:
        raise Unsupported("LayerShellQt is missing (package: layer-shell-qt).")

    def call(name, *args, result=None):
        f = lib["_ZN12LayerShellQt6Window" + name]
        f.restype = result
        return f(*args)

    surface = ctypes.c_void_p(call("3getEP7QWindow", _pointer(window), result=ctypes.c_void_p))
    call("8setScopeERK7QString", surface, _text("dock" if panel else "utility"))   # KWin shows and hides these without animation
    call("8setLayerENS0_5LayerE", surface, 2 if panel else 3)
    call("10setAnchorsE6QFlagsINS0_6AnchorEE", surface, anchors)
    call("10setMarginsERK8QMargins", surface, (ctypes.c_int * 4)(*margins))
    call("16setExclusiveZoneEi", surface, -1 if over_panels else reserve)
    call("24setKeyboardInteractivityENS0_21KeyboardInteractivityE", surface, keyboard)


def reserve(window, size):
    """Change how much of the screen maximized windows leave free, while the window is shown."""
    lib = ctypes.CDLL("libLayerShellQtInterface.so.6")
    get = lib["_ZN12LayerShellQt6Window3getEP7QWindow"]
    get.restype = ctypes.c_void_p
    lib["_ZN12LayerShellQt6Window16setExclusiveZoneEi"](ctypes.c_void_p(get(_pointer(window))), size)


def activation_token(window, then):
    """Ask KWin for the pass that lets a program started by a click come to the front. Calls then(token)."""
    try:
        lib = ctypes.CDLL("libKF6WindowSystem.so.6")
        me, serial = lib["_ZN14KWaylandExtras4selfEv"], lib["_ZN14KWaylandExtras15lastInputSerialEP7QWindow"]
        ask_for = lib["_ZN14KWaylandExtras25requestXdgActivationTokenEP7QWindowjRK7QString"]
    except (OSError, AttributeError):
        return then("")
    me.restype, serial.restype = ctypes.c_void_p, ctypes.c_uint32
    extras, number, waiting = shiboken6.wrapInstance(me(), QObject), serial(_pointer(window)), [then]

    def finish(got, token):
        if waiting and got in (number, -1):
            waiting.pop()(token)

    QObject.connect(extras, SIGNAL("xdgActivationTokenArrived(int,QString)"), finish)
    QTimer.singleShot(1000, lambda: finish(-1, ""))
    ask_for(_pointer(window), ctypes.c_uint32(number), _text(""))


def can_blur():
    try:
        check = ctypes.CDLL("libKF6WindowSystem.so.6")["_ZN14KWindowEffects17isEffectAvailableENS_6EffectE"]
    except (OSError, AttributeError):
        return False
    check.restype = ctypes.c_bool
    return check(7)


def blur(window, region):
    """Blur what is behind part of a window, if can_blur()."""
    lib = ctypes.CDLL("libKF6WindowSystem.so.6")
    lib["_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion"](_pointer(window), ctypes.c_bool(True),
                                                                     _pointer(region))


# ---------------------------------------------------------------- asking KWin

@ClassInfo({"D-Bus Interface": "macish.windows"})
class _Answer(QObject):
    def __init__(self):
        super().__init__()
        self.loop, self.value, self.error = QEventLoop(), None, None

    @Slot(str)
    def answer(self, value):
        self.value = value
        self.loop.quit()

    @Slot("QVariantMap")
    def picture(self, info):
        self.value = info
        self.loop.quit()

    @Slot(QDBusError)
    def failed(self, error):
        self.error = error.message()
        self.loop.quit()

    def wait(self, ms):
        QTimer.singleShot(ms, self.loop.quit)
        if self.value is None and self.error is None:
            self.loop.exec()
        return self.value


def ask(path, interface, method, *args, service="org.kde.KWin"):
    m = QDBusMessage.createMethodCall(service, path, interface, method)
    m.setArguments(list(args))
    reply = QDBusConnection.sessionBus().call(m)
    if reply.type() == QDBusMessage.ErrorMessage:
        raise Unsupported(reply.errorMessage())
    return reply.arguments()


def active_screen():
    """The screen with the mouse. Wayland doesn't tell programs where the mouse is."""
    try:
        name = ask("/KWin", "org.kde.KWin", "activeOutputName")[0]
    except (Unsupported, IndexError):
        name = None
    return next((s for s in QGuiApplication.screens() if s.name() == name), QGuiApplication.primaryScreen())


def windows():
    """Visible windows as (rectangle, id), topmost first."""
    bus, answer = QDBusConnection.sessionBus(), _Answer()
    name, path = f"macish-{os.getpid()}", os.path.join(RUNTIME, f"macish-{os.getpid()}.js")
    bus.registerObject("/windows", answer, QDBusConnection.ExportAllSlots)
    try:
        with open(path, "w") as f:
            f.write(WINDOWS_SCRIPT % bus.baseService())
        number = ask("/Scripting", "org.kde.kwin.Scripting", "loadScript", path, name)[0]
        ask(f"/Scripting/Script{number}", "org.kde.kwin.Script", "run")
        answer.wait(400)
        ask("/Scripting", "org.kde.kwin.Scripting", "unloadScript", name)
    except Unsupported:
        pass                    # everything else still works without the list
    finally:
        bus.unregisterObject("/windows")
        os.unlink(path)
    return [(QRect(*(round(v) for v in w[:4])), w[4]) for w in json.loads(answer.value or "[]")]


def _picture(method, target, **options):
    """KWin writes the picture into a pipe and describes it in its reply."""
    end, start = os.pipe()
    m = QDBusMessage.createMethodCall("org.kde.KWin.ScreenShot2", "/org/kde/KWin/ScreenShot2",
                                      "org.kde.KWin.ScreenShot2", method)
    options = {k.replace("_", "-"): v for k, v in options.items()}
    m.setArguments([target, options | {"native-resolution": True}, QDBusUnixFileDescriptor(start)])
    os.close(start)                                 # the message has its own copy
    answer = _Answer()                              # PySide only unpacks this reply for a typed slot
    QDBusConnection.sessionBus().callWithCallback(m, answer, SLOT("picture(QVariantMap)"), SLOT("failed(QDBusError)"),
                                                  timeout=5000)
    del m
    info = answer.wait(5000)
    with os.fdopen(end, "rb") as f:
        if not info:
            raise Unsupported(answer.error or "KWin didn't answer. Wayland needs Plasma 6.8 or newer.")
        data = f.read(info["stride"] * info["height"])
    image = QImage(data, info["width"], info["height"], info["stride"], QImage.Format(info["format"])).copy()
    image.setDevicePixelRatio(info.get("scale", 1))
    return QPixmap.fromImage(image)


def screen_picture(screen):
    return _picture("CaptureScreen", screen.name())


def window_picture(window):
    return _picture("CaptureWindow", window, include_decoration=True, include_shadow=False)


# ---------------------------------------------------------------- recording

class Screencast:
    """A live PipeWire stream of a screen or an area, until close().

    Qt has no call for KWin's screencast protocol, so this is a tiny Wayland client.
    """

    def __init__(self, area, screen_name, pointer):
        """area: a QRect, or None for the whole screen."""
        self.ids, self.globals, self.outputs, self.node, self.serial, self.error = 2, [], {}, None, None, None
        path = os.path.join(RUNTIME, os.environ.get("WAYLAND_DISPLAY", "wayland-0"))
        self.sock = socket.socket(socket.AF_UNIX)
        self.sock.settimeout(5)
        self.sock.connect(path)
        self.buffer, self.streams, self.synced = b"", set(), set()
        self.send(1, 1, self.uint(2))                                       # wl_display.get_registry
        self.roundtrip()
        cast = next((g for g in self.globals if g[1] == "zkde_screencast_unstable_v1"), None)
        if not cast or cast[2] < 5:
            raise Unsupported("Recording on Wayland needs Plasma 6.8 or newer.")
        manager = self.bind(*cast, 6)
        mouse = self.uint(2 if pointer else 1)
        if area is None:
            for g in [g for g in self.globals if g[1] == "wl_output" and g[2] >= 4]:
                self.outputs[self.bind(*g, 4)] = None
            self.roundtrip()
            output = next((i for i, name in self.outputs.items() if name == screen_name), None)
            if output is None:
                raise Unsupported(f"Screen {screen_name} not found.")
            self.send(manager, 0, self.uint(self.new_stream()) + self.uint(output) + mouse)
        else:                                                               # scale 0: the screen's own
            self.send(manager, 4, self.uint(self.new_stream()) + struct.pack(
                "=iiIIi", area.x(), area.y(), area.width(), area.height(), 0) + mouse)
        while self.node is None and not self.error:
            self.receive()
        if self.error:
            raise Unsupported(self.error)

    @staticmethod
    def uint(n):
        return struct.pack("=I", n)

    def new_id(self):
        self.ids += 1
        return self.ids

    def new_stream(self):
        self.streams.add(self.new_id())         # numbers must reach KWin in order
        return self.ids

    def send(self, obj, opcode, body=b""):
        self.sock.sendall(struct.pack("=II", obj, (len(body) + 8) << 16 | opcode) + body)

    def bind(self, number, interface, version, most):
        obj, name = self.new_id(), interface.encode() + b"\0"
        self.send(2, 0, self.uint(number) + self.uint(len(name)) + name.ljust((len(name) + 3) // 4 * 4, b"\0") +
                  self.uint(min(version, most)) + self.uint(obj))
        return obj

    def roundtrip(self):
        done = self.new_id()
        self.send(1, 0, self.uint(done))                                    # wl_display.sync
        while done not in self.synced:
            self.receive()

    def receive(self):
        data = self.sock.recv(65536)
        if not data:
            raise Unsupported("KWin closed the connection.")
        self.buffer += data
        while len(self.buffer) >= 8:
            obj, word = struct.unpack_from("=II", self.buffer)
            if len(self.buffer) < word >> 16:
                break
            body, self.buffer = self.buffer[8:word >> 16], self.buffer[word >> 16:]
            self.event(obj, word & 0xffff, body)

    def event(self, obj, opcode, body):
        def text(at):
            n = struct.unpack_from("=I", body, at)[0]
            return body[at + 4:at + 3 + n].decode()

        if obj == 1 and opcode == 0:                                        # wl_display.error
            raise Unsupported(text(8))
        if obj == 2 and opcode == 0:                                        # wl_registry.global
            self.globals.append((struct.unpack_from("=I", body)[0], text(4), struct.unpack("=I", body[-4:])[0]))
        elif obj in self.outputs and opcode == 4:                           # wl_output.name
            self.outputs[obj] = text(0)
        elif obj in self.streams:
            if opcode == 0:
                self.error = "KWin stopped the recording."
            elif opcode == 1:
                self.node = struct.unpack("=I", body)[0]
            elif opcode == 2:
                self.error = text(0) or "KWin could not start the recording."
            elif opcode == 3:
                high, low = struct.unpack("=II", body)
                self.serial = high << 32 | low
        elif opcode == 0 and len(body) == 4 and obj not in self.outputs:    # wl_callback.done
            self.synced.add(obj)

    def close(self):
        self.sock.close()
