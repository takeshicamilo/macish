// A folder opened from the Dock, as a fan or a grid. Loaded by dock.qml, which provides `win`.
import QtQuick
import org.kde.kirigami as Kirigami

Window {
    id: stack
    property var info: ({})                         // the folder in the Dock
    property var path: []                           // folders opened inside the grid
    property string order: "added"
    property var files: []
    property string view: "grid"
    property point from: Qt.point(0, 0)             // the middle of the folder's icon, inside this window
    property real iconSize: 52
    property real spread: 0                         // 0: all in the Dock, 1: open
    readonly property var here: path.length ? path[path.length - 1] : info
    readonly property int step: 62                  // between the icons of a fan
    readonly property int fanSize: Math.max(3, Math.min(10, Math.floor((Screen.height * 0.72 - 60) / step)))
    readonly property int columns: Math.max(3, Math.min(6, Math.ceil(Math.sqrt(files.length * 1.5))))
    readonly property int rows: Math.max(1, Math.min(Math.floor((Screen.height * 0.6) / 112), Math.ceil(files.length / columns)))

    color: "transparent"
    flags: Qt.Popup | Qt.FramelessWindowHint
    transientParent: win

    function open(folder, sort, list, how, middle, size) {
        info = folder; order = sort; files = list; path = []; view = how; iconSize = size
        const area = Screen, left = Screen.virtualX, up = Screen.virtualY
        if (view === "fan") {
            width = 470
            height = Math.min(files.length, fanSize) * step + 56
            x = Math.min(middle.x - 330, left + Screen.width - width)
            y = middle.y - size / 2 - 10 - height
        } else {
            width = columns * 112 + 24
            height = rows * 112 + 92
            const beside = size / 2 + 14
            x = win.edge === "bottom" ? middle.x - width / 2 : win.edge === "left" ? middle.x + beside : middle.x - beside - width
            y = win.edge === "bottom" ? middle.y - beside - height : middle.y - height / 2
            x = Math.max(left + 8, Math.min(x, left + Screen.width - width - 8))
            y = Math.max(up + 8, Math.min(y, up + Screen.height - height - 8))
        }
        from = Qt.point(middle.x - x, middle.y - y)
        grid.currentIndex = -1
        spread = 0
        show()
        opening.restart()
        page.forceActiveFocus()
        if (view === "grid") helper.blur(stack, width, height, 16)
    }
    function enter(folder) {
        path = path.concat([folder])
        files = helper.files(folder.url, order, 0)
        grid.currentIndex = -1
    }
    function back() {
        path = path.slice(0, -1)
        files = helper.files(here.url, order, 0)
        grid.currentIndex = -1
    }
    function run(file, reveal) {
        if (!file) return
        if (reveal) helper.reveal(file.url)
        else if (file.folder && view === "grid") return enter(file)
        else helper.open(file.url)
        hide()
    }
    NumberAnimation { id: opening; target: stack; property: "spread"; from: 0; to: 1; duration: 230; easing.type: Easing.OutCubic }

    component Preview: Item {
        id: preview
        property var file: ({})
        Image {
            id: photo
            anchors.fill: parent
            source: preview.file.picture || ""
            sourceSize: Qt.size(256, 256)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            mipmap: true
        }
        Kirigami.Icon {
            anchors.fill: parent
            visible: photo.status !== Image.Ready
            roundToIconSize: false
            source: preview.file.icon || ""
        }
    }
    component Name: Rectangle {                     // a label that is readable over anything
        property alias text: words.text
        property bool on: false
        width: words.width + 18; height: 25; radius: 8
        color: on ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.backgroundColor, 0.92)
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
        Text {
            id: words
            anchors.centerIn: parent
            width: Math.min(implicitWidth, 230)
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            font.pixelSize: 13
            color: parent.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
        }
    }
    // Click to open, or drag into another app.
    component Hand: MouseArea {
        id: hand
        property var file: ({})
        property Item picture: null
        property point start
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPressed: (e) => start = Qt.point(e.x, e.y)
        onPositionChanged: (e) => {
            if (pressed && !courier.Drag.active && Math.hypot(e.x - start.x, e.y - start.y) > 8)
                picture.grabToImage(image => { courier.Drag.imageSource = image.url; courier.Drag.active = true }, Qt.size(64, 64))
        }
        onClicked: (e) => stack.run(file, e.modifiers & (Qt.ControlModifier | Qt.MetaModifier))
        Item {
            id: courier
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
            Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({"text/uri-list": hand.file.url || ""})
            Drag.onDragFinished: { courier.Drag.active = false; stack.hide() }
        }
    }

    Item {
        id: page
        anchors.fill: parent
        focus: true
        Keys.onPressed: (e) => {
            const fan = stack.view === "fan", count = fan ? fanItems.count : stack.files.length, now = grid.currentIndex
            const step = {[Qt.Key_Right]: fan ? 0 : 1, [Qt.Key_Left]: fan ? 0 : -1, [Qt.Key_Down]: fan ? -1 : stack.columns, [Qt.Key_Up]: fan ? 1 : -stack.columns}[e.key]
            if (e.key === Qt.Key_Escape) stack.hide()
            else if (e.key === Qt.Key_Backspace && stack.path.length) stack.back()
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) stack.run(stack.files[now], e.modifiers & Qt.ControlModifier)
            else if (step !== undefined) grid.currentIndex = Math.max(0, Math.min(count - 1, now < 0 ? 0 : now + step))
            else return
            e.accepted = true
        }

        // -- fan
        Repeater {
            id: fanItems
            model: stack.view === "fan" ? stack.files.slice(0, stack.fanSize) : []
            Item {
                id: leaf
                required property int index
                required property var modelData
                readonly property real endX: 330 + index * index * 0.8
                readonly property real endY: stack.height - 34 - index * stack.step
                x: stack.from.x + (endX - stack.from.x) * stack.spread
                y: stack.from.y + (endY - stack.from.y) * stack.spread
                rotation: index * 1.1 * stack.spread
                opacity: Math.min(1, stack.spread * 2)
                Preview {
                    id: leafIcon
                    x: -26; y: -26; width: 52; height: 52
                    file: leaf.modelData
                    scale: stack.iconSize / 52 + (1 - stack.iconSize / 52) * stack.spread
                }
                Name {
                    x: -36 - width; y: -height / 2
                    text: leaf.modelData.name
                    opacity: stack.spread
                    on: leafHand.containsMouse || grid.currentIndex === leaf.index
                }
                Hand { id: leafHand; x: -290; y: -stack.step / 2; width: 320; height: stack.step; file: leaf.modelData; picture: leafIcon }
            }
        }
        Name {
            visible: stack.view === "fan"
            opacity: stack.spread
            x: 330 + Math.pow(fanItems.count, 2) * 0.8 - 26 - width; y: 2
            text: stack.files.length > stack.fanSize ? (stack.files.length - stack.fanSize) + " More in File Manager" : "Open in File Manager"
            on: moreHand.containsMouse
            MouseArea { id: moreHand; anchors.fill: parent; hoverEnabled: true; onClicked: { helper.open(stack.info.url); stack.hide() } }
        }

        // -- grid
        Rectangle {
            anchors.fill: parent
            visible: stack.view === "grid"
            opacity: Math.min(1, stack.spread * 1.6)
            radius: 16
            color: Qt.alpha(Kirigami.Theme.backgroundColor, helper.blurred ? 0.74 : 1)
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.17)

            Name {
                x: 12; y: 10
                visible: stack.path.length > 0
                text: "‹ " + (stack.path.length > 1 ? stack.path[stack.path.length - 2].name : stack.info.name || "")
                on: backHand.containsMouse
                MouseArea { id: backHand; anchors.fill: parent; hoverEnabled: true; onClicked: stack.back() }
            }
            Text {
                anchors { top: parent.top; topMargin: 13; horizontalCenter: parent.horizontalCenter }
                width: Math.min(implicitWidth, parent.width - (stack.path.length ? 260 : 40))
                elide: Text.ElideMiddle
                text: stack.here.name || ""
                textFormat: Text.PlainText
                color: Kirigami.Theme.textColor
                font.pixelSize: 14; font.weight: Font.DemiBold
            }
            Text {
                anchors.centerIn: parent
                visible: !stack.files.length
                text: "This folder is empty"
                color: Qt.alpha(Kirigami.Theme.textColor, 0.55)
                font.pixelSize: 14
            }
            GridView {
                id: grid
                anchors { fill: parent; topMargin: 42; bottomMargin: 44; leftMargin: 12; rightMargin: 12 }
                clip: true
                cellWidth: 112; cellHeight: 112
                model: stack.view === "grid" ? stack.files : []
                currentIndex: -1
                highlightFollowsCurrentItem: false
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: if (currentIndex >= 0 && stack.view === "grid") positionViewAtIndex(currentIndex, GridView.Contain)
                delegate: Item {
                    id: tile
                    required property int index
                    required property var modelData
                    width: 112; height: 112
                    Rectangle {
                        anchors { fill: parent; margins: 3 }
                        radius: 10
                        visible: tileHand.containsMouse || grid.currentIndex === tile.index
                        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.32)
                    }
                    Preview { id: tileIcon; x: 24; y: 9; width: 64; height: 64; file: tile.modelData }
                    Text {
                        x: 6; y: 76; width: parent.width - 12; height: 32
                        horizontalAlignment: Text.AlignHCenter
                        text: tile.modelData.name
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.pixelSize: 12
                        lineHeight: 0.95
                        color: Kirigami.Theme.textColor
                    }
                    Hand { id: tileHand; anchors.fill: parent; file: tile.modelData; picture: tileIcon }
                }
            }
            Rectangle {                             // how far it is scrolled
                visible: grid.contentHeight > grid.height
                anchors.right: parent.right; anchors.rightMargin: 4
                y: grid.y + grid.visibleArea.yPosition * grid.height
                width: 4; height: grid.visibleArea.heightRatio * grid.height; radius: 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
            }
            Name {
                anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
                text: "Open in File Manager"
                on: openHand.containsMouse
                MouseArea { id: openHand; anchors.fill: parent; hoverEnabled: true; onClicked: { helper.open(stack.here.url); stack.hide() } }
            }
        }
    }
}
