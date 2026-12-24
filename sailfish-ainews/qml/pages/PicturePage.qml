import QtQuick 2.6
import Sailfish.Silica 1.0

// A picture on the whole screen: pinch or double-tap to look closer, for
// figures with small print.
Page {
    id: page

    property var library
    property string source
    property string caption
    property real zoom: 1
    readonly property real fitScale: picture.implicitWidth > 0 && picture.implicitHeight > 0
        ? Math.min(flick.width / picture.implicitWidth, flick.height / picture.implicitHeight) : 1

    allowedOrientations: Orientation.All
    backNavigation: zoom <= 1.01        // while zoomed in, swiping moves the picture

    function zoomTo(value, center) {
        zoom = Math.max(1, Math.min(8, value))
        flick.resizeContent(flick.width * zoom, flick.height * zoom, center)
        flick.returnToBounds()
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: height
        clip: true
        onWidthChanged: page.zoomTo(1, Qt.point(0, 0))
        onHeightChanged: page.zoomTo(1, Qt.point(0, 0))

        PinchArea {
            width: Math.max(flick.contentWidth, flick.width)
            height: Math.max(flick.contentHeight, flick.height)
            property real startZoom: 1
            onPinchStarted: startZoom = page.zoom
            onPinchUpdated: page.zoomTo(startZoom * pinch.scale, pinch.center)
            onPinchFinished: flick.returnToBounds()

            Rectangle {
                anchors.fill: picture
                visible: picture.status === Image.Ready
                color: "white"
            }
            Image {
                id: picture
                anchors.centerIn: parent
                width: implicitWidth * page.fitScale * page.zoom
                height: implicitHeight * page.fitScale * page.zoom
                asynchronous: true
                // Sharp when zoomed in, without filling the memory.
                sourceSize.width: 3 * Math.max(Screen.width, Screen.height) / 2
                source: page.source
            }
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: page.zoomTo(page.zoom > 1.01 ? 1 : 3, Qt.point(mouse.x, mouse.y))
            }
        }
    }
    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: picture.status === Image.Loading
    }
    InfoLabel {
        anchors.verticalCenter: parent.verticalCenter
        visible: picture.status === Image.Error
        text: "The picture didn't load"
    }
}
