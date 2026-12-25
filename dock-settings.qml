// The settings window of the Dock. Loaded by dock.qml.
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Window {
    id: window
    title: "Dock Settings"
    width: form.implicitWidth + 60; height: form.implicitHeight + 40
    minimumWidth: width; minimumHeight: height
    color: Kirigami.Theme.backgroundColor

    component Choice: Controls.CheckBox {
        property string key
        checked: settings[key]
        onToggled: { settings[key] = checked; checked = Qt.binding(() => settings[key]) }
    }
    component Pick: Controls.RadioButton {
        property string value
        checked: settings.position === value
        onClicked: settings.position = value
    }
    Shortcut { sequences: ["Escape", "Ctrl+W"]; onActivated: window.close() }

    Kirigami.FormLayout {
        id: form
        anchors.centerIn: parent
        RowLayout {
            Kirigami.FormData.label: "Size:"
            Controls.Label { text: "Small"; opacity: 0.7 }
            Controls.Slider {
                Layout.preferredWidth: 220
                from: 24; to: 112; value: settings.size
                onMoved: settings.size = value
            }
            Controls.Label { text: "Large"; opacity: 0.7 }
        }
        Choice { id: magnify; Kirigami.FormData.label: "Magnification:"; key: "magnify"; text: "Enlarge icons under the mouse" }
        RowLayout {
            enabled: magnify.checked
            Controls.Label { text: "Less"; opacity: 0.7 }
            Controls.Slider {
                Layout.preferredWidth: 220
                from: 40; to: 160; value: settings.zoomed
                onMoved: settings.zoomed = value
            }
            Controls.Label { text: "More"; opacity: 0.7 }
        }
        RowLayout {
            Kirigami.FormData.label: "Position on screen:"
            Pick { value: "left"; text: "Left" }
            Pick { value: "bottom"; text: "Bottom" }
            Pick { value: "right"; text: "Right" }
        }
        Controls.ComboBox {
            Kirigami.FormData.label: "Minimize windows using:"
            model: ["Genie Effect", "Scale Effect"]
            currentIndex: helper.genie ? 0 : 1
            onActivated: (index) => helper.genie = index === 0
        }
        Kirigami.Separator { Kirigami.FormData.isSection: true }
        Choice { Kirigami.FormData.label: "Windows:"; key: "minimizeToApp"; text: "Minimize windows into their app's icon" }
        Choice { key: "clickMinimizes"; text: "Clicking the app in front minimizes it" }
        Choice { Kirigami.FormData.label: "Dock:"; key: "autohide"; text: "Hide and show the Dock automatically" }
        Choice { key: "follow"; text: "Move to the screen where the mouse rests at the edge" }
        Choice { key: "bounce"; text: "Bounce apps that are opening" }
        Choice { key: "indicators"; text: "Show dots under open apps" }
        Choice { key: "recentApps"; text: "Show recent apps" }
    }
}
