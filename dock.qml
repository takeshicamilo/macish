// The Dock. Loaded by the dock script, which provides `helper` and `settings`.
//
// Places along the Dock are measured from its middle, and distances from the edge of the
// screen inward, so the same code draws it at the bottom, left and right.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TM

Window {
    id: win
    readonly property string edge: settings.position
    readonly property bool side: edge !== "bottom"
    readonly property real length: side ? height : width
    readonly property int gap: 6                    // between the Dock and the edge of the screen
    readonly property real size: {                  // smaller than chosen when there are too many icons
        const most = settings.magnify ? Math.max(settings.zoomed, settings.size) : 0
        const each = 1.14 * slots + 0.26 - (most ? 3.42 : 0)
        const room = length - 40 - lines * 18 - 3.42 * most
        return Math.max(16, Math.round(length > 100 && each > 0 ? Math.min(settings.size, room / each) : settings.size))
    }
    readonly property real most: settings.magnify ? Math.max(settings.zoomed, size) : size
    readonly property real cell: size * 1.14
    readonly property real pad: Math.round(size * 0.15)
    readonly property real thick: size + 2 * pad
    readonly property int space: gap + thick + 2     // what maximized windows leave free
    readonly property int depth: gap + 0.3 * settings.size + 2 + Math.max((settings.magnify ? Math.max(settings.zoomed, settings.size) : settings.size)
                                                                          + (side ? 260 : 50), settings.size * 1.9)
    readonly property color text: Kirigami.Theme.textColor
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5

    property var tiles: []                          // in the order they are shown
    property int slots: 0                           // how many icons, and how many dividing lines
    property int lines: 0
    property real total: 0                          // the length of all icons
    property var known: ({})                        // apps already shown: their icons don't grow in again
    property var hops: ({})                         // app: {start, end} of its bouncing, on `clock`
    property real clock: 0
    property var hidden: ({})                       // windows minimized by Hide, which get no place of their own
    property bool still: true                       // no sliding about while the Dock is being placed
    property bool menuOpen: false
    property var actions: []                        // what the entries of the open menu do

    color: "transparent"
    flags: Qt.Tool | Qt.FramelessWindowHint
    title: "Dock"
    width: 1; height: 1

    // ---------------------------------------------------------------- magnifying
    //
    // Every point of the row moves away from the mouse by the area under a smooth bump.
    // The point under the mouse stays put, so icons never slip away from it.

    readonly property real reach: 3 * cell
    property real mouse: 0                          // along the Dock, from its middle
    property real zoom: settings.magnify && (over || menuOpen) && !carrying && !resizing && shown ? 1 : 0
    Behavior on zoom { NumberAnimation { duration: 130; easing.type: Easing.OutQuad } }

    function at(u) {
        if (!zoom) return u
        const d = u - mouse
        const area = d >= reach ? reach / 2 : d <= -reach ? -reach / 2
                   : d / 2 + reach / (2 * Math.PI) * Math.sin(Math.PI * d / reach)
        return u + zoom * (most / size - 1) * area
    }
    function scaleAt(u) {
        const d = Math.min(1, Math.abs(u - mouse) / reach)
        return 1 + zoom * (most / size - 1) * (1 + Math.cos(Math.PI * d)) / 2
    }

    // ---------------------------------------------------------------- showing and hiding

    property bool inside: false                     // Qt doesn't say that the mouse left while a menu was open
    readonly property bool over: inside || drop.containsDrag
    readonly property bool busy: over || menuOpen || carrying || resizing || stack.visible
    property bool shown: true
    property real slide: shown ? 0 : 1              // 1: out of the screen
    readonly property real away: slide * (thick + gap + 4)
    Behavior on slide { enabled: !win.still; NumberAnimation { duration: 190; easing.type: Easing.InOutQuad } }

    onBusyChanged: peek.restart()
    Timer {
        id: peek
        interval: win.busy ? 120 : 380              // a mouse passing by doesn't bring it out
        onTriggered: win.shown = win.busy || !settings.autohide
    }
    Connections {
        target: settings
        function onAutohideChanged() { helper.reserve(settings.autohide ? 0 : win.space); peek.restart() }
        function onPositionChanged() { win.place() }
        function onPinnedChanged() { win.sync() }
        function onRecentsChanged() { win.sync() }
        function onRecentAppsChanged() { win.remember() }
        function onMinimizeToAppChanged() { win.arrange() }
        function onPlacesChanged() { helper.watch(settings.places.map(p => p.url)); Qt.callLater(win.arrange) }
    }
    onCellChanged: Qt.callLater(arrange)
    onDepthChanged: if (!still) placeSoon.restart()
    onSpaceChanged: if (!still) spaceSoon.restart()
    Timer { id: spaceSoon; interval: 250; onTriggered: win.resizing ? restart() : helper.reserve(settings.autohide ? 0 : win.space) }
    Timer { id: placeSoon; interval: 250; onTriggered: win.resizing ? restart() : win.place() }

    function start() {
        tasks.launcherList = settings.pinned.concat(settings.recents)
        helper.watch(settings.places.map(p => p.url))
        arrange()
        place()
    }
    function place() {
        still = true
        helper.place(depth, settings.autohide ? 0 : space)
        settle.restart()
    }
    Timer { id: settle; interval: 120; onTriggered: { win.still = false; win.arrange(); peek.restart(); publish.restart() } }

    // The parts of the window that take the mouse, and the bar, whose background is blurred.
    readonly property rect bar: {
        const from = at(-total / 2) - pad, to = at(total / 2) + pad
        return box((from + to) / 2, gap - away, to - from, thick)
    }
    function box(middle, from, along, across) {
        const x = width / 2 + middle - along / 2, y = height / 2 + middle - along / 2
        return edge === "bottom" ? Qt.rect(x, height - from - across, along, across)
             : edge === "left" ? Qt.rect(from, y, across, along)
             : Qt.rect(width - from - across, y, across, along)
    }
    readonly property var region: {
        if (slide === 1) return [box(0, 0, length, 2)]
        const from = at(-total / 2) - pad, to = at(total / 2) + pad
        const all = [box((from + to) / 2, 0, to - from, Math.max(2, gap + thick - away))]
        if (zoom) {
            for (let i = -5; i < 5; i++) {          // over the magnified icons, in steps
                const a = mouse + i * reach / 5, b = a + reach / 5
                if (b < -total / 2 || a > total / 2) continue
                const lo = at(a), hi = at(b), tall = size * scaleAt((a + b) / 2)
                all.push(box((lo + hi) / 2, 0, hi - lo + 1, gap + pad + tall - away))
            }
        }
        return all
    }
    onRegionChanged: Qt.callLater(cut)
    onBarChanged: Qt.callLater(cut)
    Connections { target: helper; function onBlurredChanged() { win.cut() } }
    function cut() {
        if (length < 100) return
        helper.shape(region.map(r => [r.x, r.y, r.width, r.height]), [bar.x, bar.y, bar.width, bar.height], back.radius)
    }

    // ---------------------------------------------------------------- the apps and windows

    TM.VirtualDesktopInfo { id: desktops }
    TM.ActivityInfo { id: activities }
    TM.TasksModel {
        id: tasks
        groupMode: TM.TasksModel.GroupApplications
        groupingWindowTasksThreshold: -1
        sortMode: TM.TasksModel.SortManual
        separateLaunchers: false
        launchInPlace: true
        hideActivatedLaunchers: true
        filterByVirtualDesktop: false
        filterByScreen: false
        filterByActivity: true
        activity: activities.currentActivity
        onCountChanged: Qt.callLater(win.arrange)
    }
    TM.TasksModel {
        id: small                                   // minimized windows
        groupMode: TM.TasksModel.GroupDisabled
        sortMode: TM.TasksModel.SortDisabled
        filterNotMinimized: true
        filterByActivity: true
        activity: activities.currentActivity
        onCountChanged: Qt.callLater(win.arrange)
    }

    readonly property var role: TM.AbstractTasksModel
    function isApp(url) { return url.startsWith("applications:") || url.endsWith(".desktop") }

    // The model must know every pinned and recent app. One at a time, or all icons would blink.
    function sync() {
        const wanted = settings.pinned.concat(settings.recents), now = tasks.launcherList.map(String)
        for (const url of now) if (!wanted.includes(url)) tasks.requestRemoveLauncher(url)
        for (const url of wanted) if (!now.includes(url)) tasks.requestAddLauncher(url)
        Qt.callLater(arrange)
    }
    // Apps that ran without being pinned stay a while after closing, like on a Mac.
    function remember() {
        const running = tiles.filter(t => t.kind === "app" && t.running).map(t => t.url)
        const list = settings.recents.filter(u => !settings.pinned.includes(u))
        for (const t of tiles)
            if (t.kind === "app" && t.running && t.rank < 0 && isApp(t.url) && !list.includes(t.url))
                list.push(t.url)
        const closed = list.filter(u => !running.includes(u) && !hops[u])
        while (closed.length > (settings.recentApps ? 3 : 0)) list.splice(list.indexOf(closed.shift()), 1)
        if (list.join() !== settings.recents.join()) settings.recents = list
    }

    function each(repeater) {
        const all = []
        for (let i = 0; i < repeater.count; i++) if (repeater.itemAt(i)) all.push(repeater.itemAt(i))
        return all
    }
    // Give every tile its place in the row.
    function arrange() {
        const all = each(apps).filter(t => t.model.AppId !== "macish-dock"), row = []       // not its own settings
        const pinned = all.filter(t => t.rank >= 0).sort((a, b) => a.rank - b.rank)
        const others = all.filter(t => t.rank < 0).sort((a, b) => a.age - b.age || a.index - b.index)
        const windows = settings.minimizeToApp ? [] : each(minis).filter(t => t.wanted)
        const files = each(places)
        let u = 0, icons = 0, bars = 0
        const put = (list, section) => {
            const mine = carrying && carried.section === section
            const seen = list.filter(t => !(mine && t === carried.tile))
            for (let i = 0; i <= seen.length; i++) {
                if (carrying && target.section === section && target.index === i && !target.out) {
                    if (mine) row.push([carried.tile, u + cell / 2])
                    u += cell; icons++
                }
                if (i < seen.length) { row.push([seen[i], u + cell / 2]); u += cell; icons++ }
            }
        }
        const line = divider => { row.push([divider, u + 9]); u += 18; bars++ }
        put(pinned, "pinned")
        appsLine.used = pinned.length > 0 && others.length > 0
        if (appsLine.used) line(appsLine)
        put(others, "others")
        line(filesLine)
        put(windows, "windows")
        spot.goal = u
        put(files, "places")
        put([bin], "trash")
        starts = {pinned: 0, places: spot.goal, pinnedCount: pinned.length, placesCount: files.length, end: u}
        spot.goal -= u / 2
        slots = icons; lines = bars; total = u
        for (const [tile, middle] of row) tile.goal = middle - u / 2
        tiles = row.map(r => r[0]).filter(t => t.kind !== "line")
        for (const t of tiles) {
            if (!t.settled) { t.settled = true; if (still || known[t.key]) t.born = 1; else t.grow() }
            known[t.key] = true
        }
        remember()
        publish.restart()
    }
    property var starts: ({pinned: 0, places: 0, pinnedCount: 0, placesCount: 0, end: 0})
    Behavior on total { enabled: !win.still && !win.resizing; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }

    // Tell KWin where windows go when they are minimized.
    Timer {
        id: publish
        interval: 350
        onTriggered: {
            if (win.zoom) return restart()
            for (const t of win.each(apps))
                if (t.running) tasks.requestPublishDelegateGeometry(tasks.makeModelIndex(t.index), Qt.rect(0, 0, t.width, t.height), settings.minimizeToApp ? t : spot)
            for (const t of win.each(minis))
                if (t.wanted) small.requestPublishDelegateGeometry(small.makeModelIndex(t.index), Qt.rect(0, 0, t.width, t.height), t)
        }
    }
    Item {
        id: spot                                    // where the next minimized window will go
        property real goal: 0
        readonly property rect r: win.box(goal + win.size / 2, win.gap + win.pad, win.size, win.size)
        x: r.x; y: r.y; width: win.size; height: win.size
    }

    function windowsOf(tile) {
        const many = tile.model.IsGroupParent, list = []
        for (let i = 0; i < (many ? tasks.rowCount(tasks.makeModelIndex(tile.index)) : 1); i++) {
            const index = many ? tasks.makeModelIndex(tile.index, i) : tasks.makeModelIndex(tile.index)
            const get = r => tasks.data(index, r)
            list.push({index: index, title: get(Qt.DisplayRole), active: get(role.IsActive), minimized: get(role.IsMinimized),
                       pid: get(role.AppPid), used: +(get(role.LastActivated) || 0), ids: (get(role.WinIdList) || []).map(String)})
        }
        return list.sort((a, b) => b.used - a.used)
    }

    // ---------------------------------------------------------------- bouncing

    readonly property real beat: 0.62
    FrameAnimation {
        running: Object.keys(win.hops).length > 0
        onTriggered: win.clock += Math.min(frameTime, 0.1)
    }
    function hop(url, times) {
        if (!settings.bounce || !url || hops[url]) return
        hops[url] = {start: clock, end: clock + beat * times}
        hopsChanged()
    }
    function land(url) {                            // finish the bounce it is in
        const h = hops[url]
        if (h) { h.end = Math.min(h.end, h.start + Math.ceil(Math.max(0.01, clock - h.start) / beat) * beat); hopsChanged() }
    }
    function height_(url) {
        const h = hops[url]
        if (!h || clock >= h.end) return 0
        const t = (clock - h.start) % beat / beat
        return 4 * t * (1 - t) * (size * 0.62 + slide * thick)
    }
    onClockChanged: {
        for (const url in hops) if (clock >= hops[url].end) { delete hops[url]; hopsChanged(); Qt.callLater(remember) }
    }

    // ---------------------------------------------------------------- what clicks do

    function launch(tile) {
        hop(tile.url, 13)                           // until its window opens
        tasks.requestActivate(tasks.makeModelIndex(tile.index))
    }
    function activate(tile) {
        if (tile.kind === "window") return small.requestActivate(small.makeModelIndex(tile.index))
        if (tile.kind === "trash") return helper.open("trash:/")
        if (tile.kind === "place") return tile.info.folder ? openStack(tile) : helper.open(tile.place.url)
        if (!tile.running) return launch(tile)
        const list = windowsOf(tile), open = list.filter(w => !w.minimized)
        if (!open.length) {                         // all of them if they were hidden together, or else the last one
            const together = list.filter(w => hidden[w.ids[0]])
            for (const w of (together.length ? together : list.slice(0, 1)).reverse()) tasks.requestActivate(w.index)
        } else if (open.some(w => w.active)) {
            if (settings.clickMinimizes) for (const w of open) tasks.requestToggleMinimized(w.index)
        } else {
            for (const w of open.reverse()) tasks.requestActivate(w.index)      // the last used ends in front
        }
    }
    function hide_(tile, on) {
        const list = windowsOf(tile)
        for (const w of list) if (w.minimized !== on) {
            if (on) hidden[w.ids[0]] = true
            tasks.requestToggleMinimized(w.index)
        }
    }
    function pin(url, on) {
        const list = settings.pinned.filter(u => u !== url)
        if (on) list.push(url)
        settings.pinned = list
        if (!on) Qt.callLater(remember)
    }

    // ---------------------------------------------------------------- menus

    function openMenu(entries, tile) {
        actions = []
        const number = e => {
            if (!e) return null
            const plain = Object.assign({}, e)      // functions can't travel, so they get numbers
            if (e.act) { plain.id = actions.length; actions.push(e.act) }
            if (e.menu) plain.menu = e.menu.filter(m => m !== undefined).map(number)
            if (e.alt) plain.alt = number(e.alt)
            return plain
        }
        const list = JSON.stringify(entries.filter(e => e !== undefined).map(number))
        const r = tile ? box(tile.along, gap + pad - away, 0, tile.kind === "line" ? size : tile.width) : null
        menuOpen = true
        const from = r ? Qt.point(edge === "left" ? r.x + r.width + 8 : edge === "right" ? r.x - 8 : r.x, edge === "bottom" ? r.y - 8 : r.y)
                       : Qt.point(mouseArea.mouseX, bar.y - 8)
        helper.menu(list, from, edge)
    }
    Connections {
        target: helper
        function onMenuClosed() { win.menuOpen = false; win.inside = false }
        function onChosen(id) { if (win.actions[id]) win.actions[id]() }
        function onSettingsWanted() { win.showSettings() }
        function onScreenWanted() { win.place(); if (settings.autohide) { win.shown = true; peek.restart() } }
        function onFolderChanged(path, more) {
            for (const t of win.each(places)) if (t.info.path === path) { t.refresh(); if (more) win.hop(t.key, 1) }
        }
    }
    function showSettings() { settingsLoader.active = true; settingsLoader.item.show(); settingsLoader.item.raise(); settingsLoader.item.requestActivate() }
    Loader { id: settingsLoader; active: false; source: "dock-settings.qml" }

    function appMenu(tile) {
        const info = helper.appInfo(tile.url), list = tile.running ? windowsOf(tile) : [], known_ = !!info.path
        const menu = []
        for (const w of list) menu.push({text: w.title || tile.name, checked: w.active, icon: w.minimized ? "window-minimize" : "", act: () => tasks.requestActivate(w.index)})
        if (list.length) menu.push(null)
        if (known_ && info.recent.length) {
            menu.push({text: "Open Recent", menu: info.recent.map(f => ({text: f.name, icon: f.icon, act: () => tasks.requestOpenUrls(tasks.makeModelIndex(tile.index), [f.url])}))})
            menu.push(null)
        }
        const start = info.actions || []
        if (tile.running && known_ && !start.some(a => /new.*window/i.test(a))) menu.push({text: "New Window", act: () => tasks.requestNewInstance(tasks.makeModelIndex(tile.index))})
        start.forEach((name, i) => menu.push({text: name, act: () => helper.runAction(tile.url, i)}))
        if (start.length || (tile.running && known_)) menu.push(null)
        const options = []
        if (known_) {
            const url = tile.url, pinned = tile.rank >= 0
            options.push({text: tile.running ? "Keep in Dock" : "Remove from Dock", checked: tile.running ? pinned : undefined, act: () => {
                pin(url, tile.running ? !pinned : false)
                if (!tile.running) settings.recents = settings.recents.filter(u => u !== url)
            }})
            if (!tile.running && !pinned) options.unshift({text: "Keep in Dock", act: () => pin(url, true)})
            options.push({text: "Open at Login", checked: info.login, act: () => helper.setLogin(url, !info.login)})
            options.push({text: "Show in File Manager", act: () => helper.reveal(info.path)})
        }
        if (tile.running && desktops.numberOfDesktops > 1) {
            const move = to => { for (const w of list) tasks.requestVirtualDesktops(w.index, to) }
            options.push(null, {text: "Show on All Desktops", checked: !!tile.model.IsOnAllVirtualDesktops, act: () => move([])})
            desktops.desktopNames.forEach((name, i) => options.push({text: "Move to " + name, act: () => move([desktops.desktopIds[i]])}))
        }
        if (options.length) menu.push({text: "Options", menu: options}, null)
        if (tile.running) {
            const open = list.some(w => !w.minimized), ids = [].concat(...list.filter(w => !w.minimized).map(w => w.ids))
            menu.push({text: "Show All Windows", enabled: ids.length > 0, act: () => helper.showWindows(ids)})
            menu.push({text: open ? "Hide" : "Show", act: () => open ? hide_(tile, true) : activate(tile)})
            menu.push({text: "Quit", act: () => tasks.requestClose(tasks.makeModelIndex(tile.index)),
                       alt: {text: "Force Quit", act: () => { for (const pid of new Set(list.map(w => w.pid))) helper.forceQuit(pid) }}})
        } else {
            menu.push({text: "Open", act: () => launch(tile)})
        }
        openMenu(menu, tile)
    }
    function placeMenu(tile) {
        const info = tile.info, change = (key, value) => () => {
            settings.places = settings.places.map(p => p.url === tile.place.url ? Object.assign({}, p, {[key]: value}) : p)
        }
        const pick = (key, now, names) => Object.keys(names).map(v => ({text: names[v], checked: now === v, act: change(key, v)}))
        const menu = []
        if (info.folder) menu.push(
            {text: "Sort By", menu: pick("sort", tile.order, {name: "Name", added: "Date Added", modified: "Date Modified", kind: "Kind"})},
            {text: "Display As", menu: pick("look", tile.look, {folder: "Folder", stack: "Stack"})},
            {text: "View Content As", menu: pick("view", tile.view, {auto: "Automatic", fan: "Fan", grid: "Grid", list: "List"})}, null)
        menu.push({text: "Options", menu: [
            {text: "Remove from Dock", act: () => { settings.places = settings.places.filter(p => p.url !== tile.place.url) }},
            {text: "Show in File Manager", act: () => helper.reveal(tile.place.url)}]}, null)
        menu.push({text: "Open “" + tile.name + "”", act: () => helper.open(tile.place.url)})
        openMenu(menu, tile)
    }
    function dockMenu(tile) {
        const where = {left: "Left", bottom: "Bottom", right: "Right"}
        openMenu([
            {text: settings.autohide ? "Turn Hiding Off" : "Turn Hiding On", act: () => { settings.autohide = !settings.autohide }},
            {text: settings.magnify ? "Turn Magnification Off" : "Turn Magnification On", act: () => { settings.magnify = !settings.magnify }},
            {text: "Position on Screen", menu: Object.keys(where).map(p => ({text: where[p], checked: edge === p, act: () => { settings.position = p }}))},
            {text: "Minimize Using", menu: [
                {text: "Genie Effect", checked: helper.genie, act: () => { helper.genie = true }},
                {text: "Scale Effect", checked: !helper.genie, act: () => { helper.genie = false }}]},
            null, {text: "Dock Settings…", act: showSettings}], tile)
    }
    function openMenuFor(tile) {
        label.quiet = true
        if (!tile || tile.kind === "line") dockMenu(tile)
        else if (tile.kind === "app") appMenu(tile)
        else if (tile.kind === "place") placeMenu(tile)
        else if (tile.kind === "window") openMenu([
            {text: "Open", act: () => activate(tile)},
            {text: "Close Window", act: () => small.requestClose(small.makeModelIndex(tile.index))}], tile)
        else openMenu([
            {text: "Open", act: () => helper.open("trash:/")}, null,
            {text: "Empty Trash…", enabled: helper.trashFull, act: () => helper.emptyTrash()}], tile)
    }

    // ---------------------------------------------------------------- stacks: folders that open in the Dock

    property var stackTile: null
    property real stackClosed: 0
    function openStack(tile) {
        if (Date.now() - stackClosed < 250 && stackTile === tile) return       // this click just closed it
        stackTile = tile
        const files = helper.files(tile.info.url, tile.order, 0)
        let view = tile.view
        if (view === "auto") view = files.length <= stack.fanSize && !side ? "fan" : "grid"
        if (view === "fan" && side) view = "grid"
        if (view === "list")
            return openMenu(files.slice(0, 40).map(f => f.folder ? {text: f.name, icon: f.icon, path: f.path, sort: tile.order}
                                                                 : {text: f.name, icon: f.icon, act: () => helper.open(f.url)})
                .concat([null, {text: files.length > 40 ? (files.length - 40) + " More in File Manager" : "Open in File Manager", act: () => helper.open(tile.info.url)}]), tile)
        const r = box(tile.along, gap + pad, tile.width, tile.width)
        stack.open(tile.info, tile.order, files, view, Qt.point(x + r.x + r.width / 2, y + r.y + r.height / 2), tile.width)
    }
    Loader { id: stackLoader; source: "dock-stack.qml" }
    readonly property var stack: stackLoader.item || {visible: false, fanSize: 0}
    Connections {
        target: stackLoader.item
        function onVisibleChanged() { if (!stackLoader.item.visible) { win.stackClosed = Date.now(); win.inside = false } }
    }

    // ---------------------------------------------------------------- the mouse

    property var carried: ({})                      // the icon being dragged: {tile, section}
    property bool carrying: false
    property bool resizing: false
    property var target: ({section: "", index: 0, out: false})      // where it would go
    property point hand: Qt.point(0, 0)

    readonly property var current: over && !carrying && shown ? hit(mouse, inward) : null
    property real inward: 0                         // distance of the mouse from the edge
    function hit(u, v) {
        for (const t of tiles) if (u >= t.lo && u < t.hi && v < gap + pad + t.width) return t
        for (const t of [appsLine, filesLine]) if (t.visible && Math.abs(u - t.along) < 7 && v < gap + thick) return t
        return null
    }
    function follow(x, y) {
        mouse = side ? y - height / 2 : x - width / 2
        inward = edge === "bottom" ? height - y : edge === "left" ? x : width - x
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: win.resizing || (win.current && win.current.kind === "line") ? (win.side ? Qt.SplitHCursor : Qt.SplitVCursor) : Qt.ArrowCursor
        property point from
        property var held: null
        property real before
        property bool done                          // this press already did something
        onEntered: { win.inside = true; label.quiet = false }
        onExited: win.inside = false
        onPositionChanged: (e) => {
            if (win.menuOpen) return
            win.inside = true
            const far = pressed && Math.hypot(e.x - from.x, e.y - from.y) > 7
            if (win.resizing) {
                const by = win.edge === "bottom" ? from.y - e.y : win.edge === "left" ? e.x - from.x : from.x - e.x
                settings.size = Math.max(24, Math.min(112, before + by))
            } else if (win.carrying) {
                win.carry(e.x, e.y)
            } else if (far && held && !done && (pressedButtons & Qt.LeftButton)) {
                if (held.kind === "line") { win.resizing = true; before = settings.size }
                else if (held.kind === "app" || held.kind === "place") win.lift(held, e.x, e.y)
            } else {
                win.follow(e.x, e.y)
            }
        }
        onPressed: (e) => {
            win.inside = true
            win.follow(e.x, e.y)
            from = Qt.point(e.x, e.y)
            held = win.current
            done = false
            if (e.button !== Qt.RightButton && held && held.kind !== "line") held.dimmed = true
        }
        onPressAndHold: (e) => {                    // like a right click
            if (e.button !== Qt.LeftButton || done || win.carrying || win.resizing || !held || held.kind === "line") return
            done = true
            held.dimmed = false
            win.openMenuFor(held)
        }
        onReleased: (e) => {
            if (held && held.kind !== "line") held.dimmed = false
            if (win.resizing) { win.resizing = false; placeSoon.restart() }
            else if (win.carrying) win.putDown()
            else if (e.button === Qt.RightButton) {     // a menu opened by the press would get the release,
                const tile = held                       // and Qt would ignore the next press
                held = null
                return win.openMenuFor(tile)
            }
            else if (!done && held && held === win.current && held.kind !== "line") {
                label.quiet = true
                if (e.button === Qt.MiddleButton) { if (held.kind === "app") { win.hop(held.url, held.running ? 1 : 13); tasks.requestNewInstance(tasks.makeModelIndex(held.index)) } }
                else win.activate(held)
            }
            held = null
        }
        onCanceled: {
            if (held && held.kind !== "line") held.dimmed = false
            held = null
            win.resizing = false
            if (win.carrying) { win.carrying = false; win.carried.tile.ghost = false; ghost.hide(); win.arrange() }
        }
    }

    // Dragging an icon: along the Dock to move it, or well away from it to remove it.
    function sectionOf(tile) { return tile.kind === "place" ? "places" : tile.rank >= 0 ? "pinned" : "others" }
    function lift(tile, x, y) {
        carried = {tile: tile, section: sectionOf(tile)}
        carrying = true
        tile.ghost = true
        helper.overlay(ghost, settings.autohide ? 0 : space)
        carry(x, y)
    }
    function carry(x, y) {
        follow(x, y)
        hand = Qt.point(x, y)
        const files = carried.section === "places", out = inward > gap + thick + size * 1.6
        // An app from the right of the line joins the pinned ones only when it is moved among them.
        const among = files || carried.section === "pinned" || mouse + total / 2 < starts.pinnedCount * cell + 9
        aim(files ? "places" : among ? "pinned" : "others", out && (files || carried.section === "pinned"), carried.section)
    }
    function aim(section, out, own) {
        const count = section === "places" ? starts.placesCount - (own === "places") : starts.pinnedCount - (own === "pinned")
        const from = section === "places" ? starts.places : 0
        const index = Math.max(0, Math.min(count, Math.floor((mouse + total / 2 - from) / cell)))
        if (target.section !== section || target.index !== index || target.out !== out) {
            target = {section: section, index: section === "others" ? each(apps).filter(t => t.rank < 0).sort((a, b) => a.age - b.age || a.index - b.index).indexOf(carried.tile) : index, out: out}
            arrange()
        }
    }
    function putDown() {
        const tile = carried.tile, url = tile.kind === "place" ? tile.place.url : tile.url
        if (target.out) {
            ghost.vanish()
            carrying = false
            if (tile.kind === "place") settings.places = settings.places.filter(p => p.url !== url)
            else pin(url, false)
            if (tile.kind === "app" && !tile.running) settings.recents = settings.recents.filter(u => u !== url)
            tile.ghost = false
            return arrange()
        }
        const r = box(target.section === "pinned" ? (target.index + 0.5) * cell - total / 2 : tile.goal, gap + pad, size, size)
        ghost.fly(r.x + r.width / 2, r.y + r.height / 2, () => { tile.ghost = false })
        carrying = false
        if (target.section === "places") {
            const list = settings.places.filter(p => p.url !== url)
            list.splice(target.index, 0, settings.places.find(p => p.url === url))
            settings.places = list
        } else if (target.section === "pinned" && isApp(url)) {
            const list = settings.pinned.filter(u => u !== url)
            list.splice(target.index, 0, url)
            settings.pinned = list
        }
        arrange()
    }

    Window {
        id: ghost                                   // lined up with the Dock's window, but as large as the screen
        color: "transparent"
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowTransparentForInput
        transientParent: null
        property point at: Qt.point(0, 0)
        property var then: null
        readonly property bool out: win.carrying && win.target.out
        function local(x, y) {
            return Qt.point(win.edge === "right" ? width - win.width + x : x, win.edge === "bottom" ? height - win.height + y : y)
        }
        function fly(x, y, done) { then = done; at = local(x, y); flight.restart() }
        function vanish() { puff.restart() }
        Timer { id: flight; interval: 170; onTriggered: { ghost.hide(); ghost.then() } }
        ParallelAnimation {
            id: puff
            NumberAnimation { target: load; property: "scale"; from: 1; to: 1.5; duration: 190; easing.type: Easing.OutQuad }
            NumberAnimation { target: load; property: "opacity"; from: 0.85; to: 0; duration: 190 }
            onFinished: ghost.hide()
        }
        onVisibleChanged: if (visible) { load.scale = 1; load.opacity = 0.85; load.source = win.carried.tile }
        Item {
            id: load
            property var source: null
            readonly property point p: win.carrying ? ghost.local(win.hand.x, win.hand.y) : ghost.at
            width: win.size; height: win.size
            x: p.x - width / 2; y: p.y - height / 2
            Behavior on x { enabled: !win.carrying; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !win.carrying; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Kirigami.Icon {
                anchors.fill: parent
                roundToIconSize: false
                source: load.source ? load.source.icon : ""
            }
        }
        Bubble {
            visible: ghost.out
            text: "Remove"
            x: load.x + load.width / 2 - width / 2
            y: load.y - height - 8
        }
    }

    // Files and apps dragged here from other programs.
    property var aimedAt: null                      // the icon that would take them
    DropArea {
        id: drop
        anchors.fill: parent
        property var urls: []
        property bool app: false
        property string inserting: ""
        function look(d) {
            win.follow(d.x, d.y)
            const t = win.hit(win.mouse, win.inward), u = win.mouse + win.total / 2
            const middle = t && Math.abs(win.mouse - t.along) < t.width * (app ? 0 : 0.34)
            const takes = t && (t.kind === "trash" || middle && (t.kind === "app" || t.kind === "place" && t.info.folder))
            const next = takes ? t : null
            if (win.aimedAt !== next) { win.aimedAt = next; spring.restart() }
            const beside = !takes && (app ? "pinned" : u > win.starts.places - win.cell / 2 ? "places" : "")
            if (beside !== inserting || beside) {
                inserting = beside || ""
                win.carried = {tile: null, section: ""}
                win.carrying = !!beside
                if (beside) win.aim(beside, false, ""); else { win.target = {section: "", index: 0, out: false}; win.arrange() }
            }
        }
        function reset() {
            win.aimedAt = null; win.carrying = false; inserting = ""
            win.target = {section: "", index: 0, out: false}
            win.arrange()
        }
        onEntered: (d) => {
            urls = d.urls.map(String).filter(u => u.includes(":"))
            if (!urls.length) { d.accepted = false; return }
            app = urls.every(u => helper.launcher(u) !== "")
            look(d)
        }
        onPositionChanged: (d) => look(d)
        onExited: reset()
        onDropped: (d) => {
            const t = win.aimedAt, where = inserting, index = win.target.index
            reset()
            if (t && t.kind === "trash") helper.trash(urls.filter(u => !helper.launcher(u).startsWith("applications:")))    // not installed apps
            else if (t && t.kind === "place") helper.moveInto(urls, t.info.url)
            else if (t) { win.hop(t.url, t.running ? 1 : 13); tasks.requestOpenUrls(tasks.makeModelIndex(t.index), urls) }
            else if (where === "pinned") {
                const more = urls.map(u => helper.launcher(u)), list = settings.pinned.filter(u => !more.includes(u))
                list.splice(index, 0, ...more)
                settings.pinned = list
            } else if (where === "places") {
                const have = settings.places.map(p => p.url), list = settings.places.slice()
                list.splice(index, 0, ...urls.filter(u => u.startsWith("file:") && !have.includes(u)).map(u => ({url: u})))
                settings.places = list
            }
            d.accept(Qt.CopyAction)                 // the other program must not delete anything itself
        }
        Timer {                                     // wait over an app to bring it forward and drop into its window
            id: spring
            interval: 900
            onTriggered: if (win.aimedAt && win.aimedAt.kind === "app" && win.aimedAt.running) win.activate(win.aimedAt)
        }
    }

    // ---------------------------------------------------------------- what it looks like

    component Bubble: Rectangle {
        property alias text: words.text
        readonly property int longest: win.side ? 225 : 340
        width: Math.min(words.implicitWidth, longest) + 22; height: 26
        radius: 7
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.94)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        Text {
            id: words
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.longest)
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            maximumLineCount: 1
            font.pixelSize: 13
            color: Kirigami.Theme.textColor
        }
    }

    component Spot: Item {                          // something with a place in the row
        property string kind: ""
        property real span: win.cell
        property real goal: 0
        property real pos: goal
        property bool settled: false
        Behavior on pos { enabled: !win.still && !win.resizing && settled; NumberAnimation { duration: 210; easing.type: Easing.OutCubic } }
        readonly property real lo: win.at(pos - span / 2)
        readonly property real hi: win.at(pos + span / 2)
        readonly property real along: (lo + hi) / 2
    }

    component Tile: Spot {
        id: tile
        property string key: ""
        property string name: ""
        property var icon: ""
        property bool running: false
        property bool ghost: false                  // it is being dragged
        property bool dimmed: false                 // it is being pressed
        property real born: 0
        property real lift: 0
        property bool plain: false                  // it draws itself
        readonly property real k: (hi - lo) / span * born
        readonly property rect r: win.box(along, win.gap + win.pad - win.away + lift, win.size * k, win.size * k)
        default property alias content: face.data
        function grow() { growing.start() }
        NumberAnimation { id: growing; target: tile; property: "born"; from: 0; to: 1; duration: 210; easing.type: Easing.OutCubic }
        x: r.x; y: r.y; width: win.size * k; height: width
        visible: settled && !ghost
        Accessible.role: Accessible.Button
        Accessible.name: name
        Accessible.onPressAction: win.activate(tile)

        Item {
            id: face                                // drawn once at full size, then scaled
            width: win.most; height: win.most
            scale: tile.width / width
            transformOrigin: Item.TopLeft
            layer.enabled: true
            layer.mipmap: true
            layer.smooth: true
            opacity: win.aimedAt && win.aimedAt !== tile ? 0.55 : 1
            Kirigami.Icon {
                anchors.fill: parent
                visible: !tile.plain
                roundToIconSize: false
                animated: false
                source: tile.icon
                fallback: "application-x-executable"
            }
        }
        Rectangle {                                 // a pressed or chosen icon gets darker
            anchors.fill: parent
            radius: width * 0.22
            visible: tile.dimmed || win.aimedAt === tile
            color: tile.dimmed ? Qt.rgba(0, 0, 0, 0.25) : Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
        }
    }

    Rectangle {
        id: back
        x: win.bar.x; y: win.bar.y; width: win.bar.width; height: win.bar.height
        radius: Math.round(win.thick * 0.3)
        color: Qt.alpha(Kirigami.Theme.backgroundColor, helper.blurred ? 0.5 : 0.94)
        border.color: Qt.alpha(win.dark ? "white" : "black", 0.17)
    }

    component Line: Spot {
        id: line
        property bool used: true
        kind: "line"
        span: 18
        settled: true
        visible: used
        readonly property rect r: win.box(along, win.gap - win.away + win.thick * 0.19, 1, win.thick * 0.62)
        x: r.x; y: r.y; width: r.width; height: r.height
        Rectangle { anchors.fill: parent; color: Qt.alpha(win.text, 0.28) }
    }
    Line { id: appsLine; used: false }
    Line { id: filesLine }

    Repeater {
        id: apps
        model: tasks
        Tile {
            id: app
            required property int index
            required property var model
            readonly property string url: String(model.LauncherUrlWithoutIcon || "")
            readonly property int rank: settings.pinned.indexOf(url)
            readonly property int age: { const i = settings.recents.indexOf(url); return i < 0 ? 1000 : i }
            readonly property bool starting: !!model.IsStartup
            readonly property bool calling: !!model.IsDemandingAttention
            readonly property var news: running && helper.badges[url] || ({})
            kind: "app"
            key: url || String((model.WinIdList || [index])[0])
            name: model.AppName || model.display || ""
            icon: model.decoration
            running: !!model.IsWindow || !!model.IsGroupParent
            lift: win.height_(url)
            onUrlChanged: Qt.callLater(win.arrange)
            onRunningChanged: { if (running) win.land(url); Qt.callLater(win.arrange) }
            onStartingChanged: if (starting) win.hop(url, 25)
            onCallingChanged: if (calling && !model.IsActive) win.hop(url, 12); else win.land(url)
            Component.onCompleted: {
                if (starting) win.hop(url, 25)
                else if (running) win.land(url)
                Qt.callLater(win.arrange)
            }
            Component.onDestruction: Qt.callLater(win.arrange)

            Rectangle {                             // unread messages
                visible: !!app.news["count-visible"] && app.news.count > 0
                anchors { right: parent.right; top: parent.top }
                height: parent.height * 0.36; width: Math.max(height, amount.implicitWidth + height * 0.55)
                radius: height / 2
                color: "#ff3b30"
                Text {
                    id: amount
                    anchors.centerIn: parent
                    text: app.news.count > 999 ? "999+" : app.news.count || ""
                    color: "white"
                    font.pixelSize: Math.max(1, parent.height * 0.66)
                    font.weight: Font.Medium
                }
            }
            Rectangle {                             // progress, as of a download
                visible: !!app.news["progress-visible"]
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: parent.height * 0.06 }
                width: parent.width * 0.84; height: parent.height * 0.11
                radius: height / 2
                color: Qt.rgba(0, 0, 0, 0.6)
                border.color: Qt.rgba(1, 1, 1, 0.5)
                Rectangle {
                    x: 2; y: 2
                    height: parent.height - 4; radius: height / 2
                    width: Math.max(height, (parent.width - 4) * Math.max(0, Math.min(1, app.news.progress || 0)))
                    color: "white"
                }
            }
        }
    }
    Repeater {                                      // the dots under running apps
        model: apps.count
        Rectangle {
            required property int index
            readonly property var tile: win.tiles.length ? apps.itemAt(index) : null
            readonly property real wide: Math.max(3, Math.round(win.size * 0.075))
            readonly property rect r: tile ? win.box(tile.along, win.gap - win.away + (win.pad - wide) / 2, wide, wide) : Qt.rect(0, 0, 0, 0)
            visible: settings.indicators && !!tile && tile.running && tile.visible
            x: r.x; y: r.y; width: wide; height: wide; radius: wide / 2
            color: Qt.alpha(win.text, 0.8)
        }
    }

    Repeater {
        id: minis
        model: small
        Tile {
            id: mini
            required property int index
            required property var model
            readonly property string window: String((model.WinIdList || [""])[0])
            readonly property bool wanted: !settings.minimizeToApp && !!model.IsMinimized && !!window && !win.hidden[window]
            property string shot: ""
            kind: "window"
            key: window
            name: model.display || model.AppName || ""
            icon: model.decoration
            plain: !!shot
            settled: false
            visible: wanted && settled
            onWantedChanged: Qt.callLater(win.arrange)
            Component.onCompleted: { capture.start(); Qt.callLater(win.arrange) }
            Component.onDestruction: {
                delete win.known[window]; delete win.hidden[window]
                Qt.callLater(helper.forget, window)
                Qt.callLater(win.arrange)
            }
            Timer { id: capture; interval: 30; onTriggered: if (mini.wanted) helper.capture(mini.window, true) }
            Connections {
                target: helper
                function onCaptured(id) { if (id === mini.window) mini.shot = "image://window/" + id.slice(1, -1) + "?" + Date.now() }
            }
            Image {
                id: photo
                anchors.fill: parent
                source: mini.shot
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }
            Kirigami.Icon {                         // which app it belongs to
                visible: mini.plain
                x: (parent.width + photo.paintedWidth) / 2 - width * 0.8
                y: Math.min(parent.height - height, (parent.height + photo.paintedHeight) / 2 - height * 0.6)
                width: parent.width * 0.42; height: width
                roundToIconSize: false
                source: mini.icon
            }
        }
    }

    Repeater {
        id: places
        model: settings.places
        Tile {
            id: item
            required property int index
            required property var modelData
            readonly property var place: modelData
            readonly property string order: place.sort || "added"
            readonly property string look: place.look || "stack"
            readonly property string view: place.view || "auto"
            property var info: ({})
            property var first: []                  // the first files, for a stack
            readonly property bool piled: !!info.folder && look === "stack" && first.length > 0
            function refresh() {
                info = helper.file(place.url)
                first = info.folder && look === "stack" ? helper.files(place.url, order, 3).reverse() : []
            }
            kind: "place"
            key: place.url
            name: info.name || decodeURIComponent(place.url.split("/").pop())
            icon: info.icon || "unknown"
            plain: piled || !!info.picture
            lift: win.height_(key)
            Component.onCompleted: { refresh(); Qt.callLater(win.arrange) }
            Component.onDestruction: Qt.callLater(win.arrange)
            Image {
                anchors.fill: parent
                visible: !item.piled && !!item.info.picture
                source: visible ? item.info.picture : ""
                sourceSize: Qt.size(256, 256)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            Repeater {
                model: item.piled ? item.first : []
                Item {
                    required property int index
                    required property var modelData
                    readonly property int below: item.first.length - 1 - index
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: parent.height * (0.07 - 0.075 * below)
                    width: parent.width * (0.86 - 0.08 * below); height: width
                    Image {
                        id: preview
                        anchors.fill: parent
                        source: modelData.picture
                        sourceSize: Qt.size(256, 256)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        mipmap: true
                    }
                    Kirigami.Icon {
                        anchors.fill: parent
                        visible: preview.status !== Image.Ready
                        roundToIconSize: false
                        source: modelData.icon
                    }
                }
            }
        }
    }
    Tile {
        id: bin
        kind: "trash"
        key: "trash"
        name: "Trash"
        icon: helper.trashFull ? "user-trash-full" : "user-trash"
    }

    // The name of the icon under the mouse.
    Bubble {
        id: label
        property bool quiet: false                  // after a click, until the mouse moves on
        readonly property var tile: win.aimedAt || win.current
        onTileChanged: quiet = false
        visible: !!tile && tile.kind !== "line" && !quiet && !win.menuOpen && !win.stack.visible && win.slide < 0.5 && !!tile.name
        text: tile && tile.name ? tile.name : ""
        readonly property real clear: tile && tile.r ? 10 : 0
        x: !tile || !tile.r ? 0
         : win.side ? (win.edge === "left" ? tile.r.x + tile.r.width + clear : tile.r.x - width - clear)
         : Math.max(4, Math.min(win.width - width - 4, tile.r.x + tile.r.width / 2 - width / 2))
        y: !tile || !tile.r ? 0
         : win.side ? tile.r.y + tile.r.height / 2 - height / 2 : tile.r.y - height - clear
    }
}
