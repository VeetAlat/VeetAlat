import QtQuick 2.6
import Sailfish.Silica 1.0
import org.nemomobile.lipstick 0.1
import com.jolla.lipstick 0.1
import Sailfish.Lipstick 1.0
import "../statusarea"

// A stand-in for the home screen's HomeLayer.qml (Jolla's, which isn't kept
// here; tests/get-jolla-files.sh fetches the real ones), shaped the way the
// patch cares about: the root is the "homescreen", its status bar is
// "statusBar" in a container, and the file ends with a nested object.
Pannable {
    id: homescreen

    property alias statusBar: statusBar

    Item {
        id: statusContainer

        anchors.centerIn: parent
        width: Lipstick.compositor.width
        height: Lipstick.compositor.height

        StatusBar {
            id: statusBar

            property real opacityFromY: 1.0

            backgroundVisible: true
            updatesEnabled: Lipstick.compositor.homeActive
            opacity: Math.min(1.0, opacityFromY)
        }
    }

    Item {
        id: lastThing

        property string state
    }
}
