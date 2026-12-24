import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/forums.js" as Forums
import "../js/text.js" as Text2

// One forum's tab: how it is sorted, and its posts. More posts load on
// reaching the end.
TopList {
    id: list

    property var library
    property var store
    property real now: Date.now()
    signal refreshAllRequested()

    model: store.model
    clip: true

    Connections {
        target: list.store
        onSwitched: list.toTop()
        onRefreshed: list.toTop()
    }

    // Close to the end: fetch the next page.
    onContentYChanged: {
        if (count > 0 && contentHeight > 0 && contentY - originY + 2 * height > contentHeight
                && store.error === "") {
            store.loadMore()
        }
    }

    PullDownMenu {
        busy: list.store.loading
        MenuItem {
            text: "About"
            onClicked: pageStack.push(Qt.resolvedUrl("AboutPage.qml"), { library: list.library })
        }
        MenuItem {
            text: "Settings"
            onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"), { library: list.library })
        }
        MenuItem {
            text: "Saved posts"
            onClicked: pageStack.push(Qt.resolvedUrl("SavedPage.qml"), { library: list.library })
        }
        MenuItem {
            text: "Search"
            onClicked: pageStack.push(Qt.resolvedUrl("SearchPage.qml"),
                                      { library: list.library, forumKey: list.store.forumKey })
        }
        MenuItem {
            text: "Refresh both"
            onClicked: list.refreshAllRequested()
        }
    }

    header: Column {
        width: list.width
        spacing: Theme.paddingSmall
        bottomPadding: Theme.paddingSmall

        PageHeader {
            title: list.store.forum.name
            description: list.store.about
        }
        ChipRow {
            choices: Forums.SORTS
            selected: list.store.sortKey
            onChosen: list.store.select(key)
        }
        ChipRow {
            visible: list.store.sortKey === "top"
            choices: Forums.PERIODS
            selected: list.store.periodKey
            onChosen: list.store.selectPeriod(key)
        }
        ChipRow {
            visible: list.store.forum.aiFilter
            choices: [{ key: "ai", name: "Only about AI" }, { key: "all", name: "All topics" }]
            selected: list.library.aiOnly ? "ai" : "all"
            onChosen: list.library.setAiOnly(key === "ai")
        }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            wrapMode: Text.Wrap
            font.pixelSize: Theme.fontSizeExtraSmall
            color: list.store.error !== "" ? Theme.errorColor : Theme.secondaryColor
            text: {
                var store = list.store
                var when = Text2.relativeTime(store.fetched, list.now)
                if (store.loading) return "Loading…"
                if (store.error !== "") {
                    return store.error + (store.count > 0 && when !== "" ? " Showing the list from " + when + "." : "")
                }
                return when !== "" ? "Updated " + when : " "
            }
        }
    }

    delegate: PostItem {
        width: list.width
        library: list.library
        post: list.store.posts[postId]
        now: list.now
        byActivity: list.store.sortKey === "active"
    }

    footer: Item {
        width: list.width
        height: Theme.itemSizeLarge
        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Small
            running: list.store.loadingMore
        }
        Label {
            anchors.centerIn: parent
            visible: list.store.atEnd && list.count > 0
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: "That's all of them"
        }
        Button {
            anchors.centerIn: parent
            visible: list.count > 0 && !list.store.loadingMore && !list.store.atEnd && !list.store.loading
            text: "Load more"
            onClicked: list.store.loadMore()
        }
    }

    ViewPlaceholder {
        enabled: list.count === 0 && !list.store.loading
        text: list.store.error !== "" ? "No posts to show" : "Nothing here"
        hintText: "Pull down to refresh"
    }
    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: list.count === 0 && list.store.loading
    }
    VerticalScrollDecorator { }
}
