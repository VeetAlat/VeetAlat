import QtQuick 2.6
import Sailfish.Silica 1.0

// The tabs at the bottom of the screen, one for each forum.
Item {
    id: bar

    property var stores: []
    property int currentIndex: 0
    signal selected(int index)

    height: Theme.itemSizeMedium

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)
    }
    Row {
        anchors.fill: parent
        Repeater {
            model: bar.stores
            delegate: BackgroundItem {
                id: tab

                readonly property var forum: modelData.forum
                readonly property bool current: index === bar.currentIndex

                width: bar.width / Math.max(1, bar.stores.length)
                height: bar.height
                onClicked: bar.selected(index)

                Label {
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width - 2 * Theme.paddingMedium)
                    truncationMode: TruncationMode.Fade
                    font.bold: tab.current
                    color: tab.current || tab.highlighted ? Theme.highlightColor : Theme.secondaryColor
                    text: tab.forum.shortName || tab.forum.name
                }
                // The current tab's line, in its forum's colour.
                Rectangle {
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
                    width: tab.current ? parent.width : 0
                    height: Math.max(3, Theme.paddingSmall / 2)
                    color: tab.forum.color
                    Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }
                }
            }
        }
    }
}
