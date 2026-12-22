import QtQuick 2.6
import Sailfish.Silica 1.0

// A stand-in for the home screen (HomeLayer.qml) that loads in the SDK,
// with what the patch's block uses: "homescreen", and its status bar
// "statusBar" in a container, faded by a binding like the real one's.
// bar-layout-test.sh patches it with the real helper and block, so the
// test runs the block as it goes into the phone's file.
Item {
    id: homescreen

    property alias statusBar: statusBar
    // The stand-in StatusArea's settings.
    property var fake: ({ corner: 40, battery: 34, left: 1, right: 3 })

    width: 560
    height: 1000

    Item {
        id: statusContainer

        anchors.centerIn: parent
        width: parent.width
        height: parent.height

        Item {
            id: statusBar

            objectName: "homeStatusBar"
            property bool updatesEnabled: true
            property real opacityFromY: 1.0

            width: parent.width
            height: 80
            opacity: Math.min(1.0, opacityFromY)

            MouseArea {
                objectName: "homeStatusBarTaps"
                anchors.fill: parent
            }
        }
    }
}
