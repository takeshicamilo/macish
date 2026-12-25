// The search window. Loaded by the spotlight script, which provides `helper`.
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.milou as Milou

Window {
    id: win
    readonly property int pad: 24                   // room for the shadow
    readonly property int barHeight: 58
    readonly property int row: 40
    readonly property color text: Kirigami.Theme.textColor
    readonly property color faint: Qt.alpha(text, 0.55)
    property bool chosen: false                     // moved with the arrow keys or mouse
    property bool runWhenReady: false
    property point mouse: Qt.point(-1, -1)          // where the mouse rested when results appeared
    property double edited: 0
    property double shown: 0

    width: 680 + 2 * pad
    height: barHeight + 9 * row + 5 * 26 + 2 * pad
    color: "transparent"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    title: "Spotlight"

    function open() {
        input.text = ""
        mouse = Qt.point(-1, -1)
        shown = Date.now()
        show()
        raise()
        input.forceActiveFocus()
        helper.activate()
    }
    function close_() {
        hide()
        input.text = ""
        runWhenReady = false
    }
    function choose(i) {
        list.currentIndex = i
        chosen = true
    }
    function move(step) {
        if (list.count) choose((list.currentIndex + step + list.count) % list.count)
    }
    function run(reveal) {
        // Enter right after typing: wait for the results of what was typed.
        if (!chosen && (results.querying || !list.count) && Date.now() - edited < 1500 && input.text) {
            runWhenReady = true
            return
        }
        runWhenReady = false
        const item = list.currentItem
        if (!item) return
        if (reveal && item.file) {
            helper.reveal(item.file)
            close_()
        } else if (results.run(results.index(list.currentIndex, 0))) {
            close_()
        }
    }
    onActiveChanged: if (!active && Date.now() - shown > 300) close_()

    Milou.ResultsModel {
        id: results
        queryString: input.text.trim()
        limit: 9
        onQueryStringChangeRequested: (queryString, pos) => {
            input.text = queryString
            input.cursorPosition = pos < 0 ? queryString.length : pos
        }
        onQueryingChanged: if (!querying && win.runWhenReady) win.run(false)
        onRowsInserted: if (!win.chosen) list.currentIndex = 0
    }

    Repeater {                                      // soft shadow
        model: win.pad - 4
        Rectangle {
            required property int index
            x: card.x - index; y: card.y - index + 5
            width: card.width + 2 * index; height: card.height + 2 * index
            radius: card.radius + index
            color: Qt.rgba(0, 0, 0, 0.011)
        }
    }

    Rectangle {
        id: card
        x: win.pad; y: win.pad
        width: win.width - 2 * win.pad
        height: win.barHeight + (list.count ? Math.min(list.contentHeight, win.height - win.barHeight - 2 * win.pad - 9) + 9 : 0)
        radius: 14
        color: Qt.alpha(Kirigami.Theme.backgroundColor, helper.blurred ? 0.82 : 1)
        border.color: Qt.alpha(win.text, 0.18)
        clip: true
        onHeightChanged: helper.shape(x, y, width, height, radius)
        Component.onCompleted: helper.shape(x, y, width, height, radius)

        Item {
            id: bar
            width: parent.width; height: win.barHeight

            Kirigami.Icon {
                x: 18; anchors.verticalCenter: parent.verticalCenter
                width: 24; height: 24
                source: "search-symbolic"; fallback: "search"
                color: win.faint; isMask: true
            }
            TextInput {
                id: input
                anchors { left: parent.left; leftMargin: 54; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                color: win.text
                selectionColor: Kirigami.Theme.highlightColor
                selectedTextColor: Kirigami.Theme.highlightedTextColor
                font.pixelSize: 24
                font.weight: Font.Light
                clip: true
                focus: true
                onTextChanged: { win.chosen = false; win.runWhenReady = false; win.edited = Date.now() }
                Keys.onPressed: (e) => {
                    const mod = e.modifiers & (Qt.ControlModifier | Qt.MetaModifier)
                    if (e.key === Qt.Key_Escape) { if (text) text = ""; else win.close_() }
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) win.move(1)
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) win.move(-1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.run(mod)
                    else if (e.key === Qt.Key_C && mod && !selectedText && list.currentItem) helper.copy(list.currentItem.title)
                    else return
                    e.accepted = true
                }
                Text {
                    visible: !input.text
                    text: "Spotlight Search"
                    color: Qt.alpha(win.text, 0.35)
                    font: input.font
                }
            }
        }
        Rectangle {
            visible: list.count
            y: win.barHeight; width: parent.width; height: 1
            color: Qt.alpha(win.text, 0.12)
        }
        ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: bar.bottom; bottom: parent.bottom; topMargin: 2; bottomMargin: 7; leftMargin: 8; rightMargin: 8 }
            visible: count
            clip: true
            model: input.text.trim() ? results : null
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            section.property: "category"
            section.delegate: Text {
                required property string section
                width: ListView.view.width; height: 26
                leftPadding: 10; bottomPadding: 3
                verticalAlignment: Text.AlignBottom
                text: section
                color: win.faint
                font.pixelSize: 11; font.weight: Font.DemiBold
            }
            delegate: Rectangle {
                id: entry
                required property var model
                required property int index
                readonly property bool on: ListView.isCurrentItem
                readonly property string title: model.display || ""
                readonly property string file: {
                    const url = model.urls && model.urls.length ? String(model.urls[0]) : ""
                    return url.startsWith("file:") && !url.endsWith(".desktop") ? url : ""
                }
                width: ListView.view.width; height: win.row
                radius: 8
                color: on ? Kirigami.Theme.highlightColor : "transparent"

                Kirigami.Icon {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26
                    source: entry.model.decoration
                }
                Text {
                    id: name
                    x: 46; anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 60)
                    text: entry.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: 15
                    color: entry.on ? Kirigami.Theme.highlightedTextColor : win.text
                }
                Text {
                    anchors { left: name.right; leftMargin: 10; right: parent.right; rightMargin: 12; baseline: name.baseline }
                    text: entry.model.subtext || ""
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.pixelSize: 12
                    color: entry.on ? Qt.alpha(Kirigami.Theme.highlightedTextColor, 0.75) : win.faint
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: (e) => {
                        const at = mapToGlobal(e.x, e.y), moved = win.mouse.x >= 0 && (at.x !== win.mouse.x || at.y !== win.mouse.y)
                        win.mouse = Qt.point(at.x, at.y)
                        if (moved) win.choose(entry.index)
                    }
                    onClicked: (e) => { win.choose(entry.index); win.run(e.modifiers & (Qt.ControlModifier | Qt.MetaModifier)) }
                }
            }
        }
    }
}
