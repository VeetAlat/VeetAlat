import QtQuick 2.6
import Sailfish.Silica 1.0

// One of a row of choices; the current one is filled and outlined.
MouseArea {
    id: chip

    property string text
    property bool selected
    readonly property bool down: pressed && containsMouse

    height: Theme.itemSizeExtraSmall * 0.85

    Rectangle {
        anchors.fill: parent
        radius: Theme.paddingSmall
        color: chip.selected || chip.down
               ? Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)
               : Theme.rgba(Theme.primaryColor, 0.08)
        border.width: chip.selected ? 2 : 0
        border.color: Theme.highlightColor
    }
    Label {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, parent.width - Theme.paddingSmall)
        truncationMode: TruncationMode.Fade
        font.pixelSize: Theme.fontSizeExtraSmall
        font.bold: chip.selected
        color: chip.selected || chip.down ? Theme.highlightColor : Theme.primaryColor
        text: chip.text
    }
}
