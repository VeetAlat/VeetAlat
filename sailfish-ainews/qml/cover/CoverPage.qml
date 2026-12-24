import QtQuick 2.0
import Sailfish.Silica 1.0
import "../js/text.js" as Text2

// The top posts of both forums, one at a time.
CoverBackground {
    id: cover

    property var stores: []
    property int shown: 0

    // The first three of each tab's list, taking turns.
    readonly property var headlines: {
        var out = [], first = stores[0], second = stores[1]
        if (!first || !second || first.count + second.count < 0) return out
        for (var i = 0; i < 3; i++) {
            if (first.at(i)) out.push({ forum: first.forum, post: first.at(i) })
            if (second.at(i)) out.push({ forum: second.forum, post: second.at(i) })
        }
        return out
    }
    readonly property var current: headlines.length > 0 ? headlines[shown % headlines.length] : null

    Timer {
        interval: 7000
        repeat: true
        running: cover.status === Cover.Active && cover.headlines.length > 1
        onTriggered: cover.shown++
    }

    Column {
        x: Theme.paddingLarge
        y: Theme.paddingLarge
        width: parent.width - 2 * x
        spacing: Theme.paddingSmall

        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.highlightColor
            text: cover.current ? cover.current.forum.shortName || cover.current.forum.name : "AI News"
        }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 6
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeSmall
            text: cover.current ? cover.current.post.title
                  : cover.stores.length > 0 && cover.stores[0].loading ? "Loading…" : "No posts yet"
        }
        Label {
            width: parent.width
            visible: !!cover.current
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
            text: cover.current ? Text2.karma(cover.current.post.karma) + " karma" : ""
        }
    }

    CoverActionList {
        CoverAction {
            iconSource: "image://theme/icon-cover-refresh"
            onTriggered: {
                for (var i = 0; i < cover.stores.length; i++) cover.stores[i].refresh()
            }
        }
        CoverAction {
            iconSource: "image://theme/icon-cover-next"
            onTriggered: cover.shown++
        }
    }
}
