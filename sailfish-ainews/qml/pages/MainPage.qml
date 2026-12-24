import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// The two forums side by side: swipe between them, or tap a tab at the
// bottom of the screen.
Page {
    id: page

    property var library
    property var stores: []
    property alias currentTab: tabs.currentIndex
    readonly property Item currentList: tabs.currentIndex === 1 ? secondList : firstList

    allowedOrientations: Orientation.All

    // Keeps "5 min ago" labels current.
    property real now: Date.now()
    Timer {
        interval: 60000
        repeat: true
        running: Qt.application.active
        triggeredOnStart: true
        onTriggered: page.now = Date.now()
    }

    function refreshAll() {
        for (var i = 0; i < stores.length; i++) stores[i].refresh()
    }
    // Old lists are fetched again when the app comes back, but never under
    // the finger: a list scrolled down stays as it is.
    function refreshStale() {
        if (firstList.atTop) stores[0].refreshIfStale()
        if (secondList.atTop) stores[1].refreshIfStale()
    }
    Connections {
        target: Qt.application
        onActiveChanged: if (Qt.application.active) page.refreshStale()
    }
    Component.onCompleted: {
        tabs.currentIndex = library.recall("tab", "0") === "1" ? 1 : 0
        tabs.positionViewAtIndex(tabs.currentIndex, ListView.SnapPosition)
        tabs.started = true
        for (var i = 0; i < stores.length; i++) stores[i].refreshIfStale()
    }

    ListView {
        id: tabs

        property bool started: false

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: bar.top
        }
        clip: true
        orientation: ListView.Horizontal
        snapMode: ListView.SnapOneItem
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: 0
        highlightMoveDuration: 250
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 4 * Math.max(Screen.width, Screen.height)   // both stay alive
        onCurrentIndexChanged: if (started) page.library.remember("tab", currentIndex)
        // Turning the phone changes the pages' width.
        onWidthChanged: positionViewAtIndex(currentIndex, ListView.SnapPosition)

        model: VisualItemModel {
            ForumList {
                id: firstList
                width: tabs.width
                height: tabs.height
                library: page.library
                store: page.stores[0]
                now: page.now
                onRefreshAllRequested: page.refreshAll()
            }
            ForumList {
                id: secondList
                width: tabs.width
                height: tabs.height
                library: page.library
                store: page.stores[1]
                now: page.now
                onRefreshAllRequested: page.refreshAll()
            }
        }
    }

    ForumTabs {
        id: bar
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        stores: page.stores
        currentIndex: tabs.currentIndex
        onSelected: {
            if (index === tabs.currentIndex) page.currentList.toTop()
            else tabs.currentIndex = index
        }
    }
}
