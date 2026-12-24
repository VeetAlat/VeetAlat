import QtQuick 2.6
import Sailfish.Silica 1.0
import "../js/text.js" as Text2

// One post in a list. Tapping opens it whole in the app; press and hold to
// save it, open it in the browser or copy its link.
ListItem {
    id: item

    property var library
    property var post
    property real now: Date.now()
    property bool byActivity: false   // tell when it was last commented, not posted

    readonly property bool read: library.revision >= 0 && library.isRead(post.id)
    readonly property bool saved: library.revision >= 0 && library.isSaved(post.id)

    contentHeight: column.height + 2 * Theme.paddingMedium
    onClicked: library.openPost(post)

    menu: ContextMenu {
        MenuItem {
            text: item.saved ? "Remove from saved" : "Save for offline reading"
            onClicked: item.library.toggleSaved(item.post)
        }
        MenuItem {
            text: "Comments (" + item.post.comments + ")"
            onClicked: item.library.openComments(item.post)
        }
        MenuItem {
            text: item.read ? "Mark as unread" : "Mark as read"
            onClicked: item.read ? item.library.markUnread(item.post.id) : item.library.markOpened(item.post)
        }
        MenuItem {
            text: "Open in the browser"
            onClicked: item.library.browse(item.post.page)
        }
        MenuItem {
            text: "Copy link"
            onClicked: Clipboard.text = item.post.page
        }
    }

    Column {
        id: column
        x: Theme.horizontalPageMargin
        y: Theme.paddingMedium
        width: parent.width - 2 * x
        spacing: Theme.paddingSmall / 2

        Label {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeMedium
            color: item.highlighted ? Theme.highlightColor : item.read ? Theme.secondaryColor : Theme.primaryColor
            text: item.post.title
        }
        Label {
            width: parent.width
            visible: item.library.previews && !item.read && text !== ""
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
            text: item.post.summary
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryHighlightColor
            text: Text2.authors(item.post)
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryHighlightColor
            text: [item.saved ? "Saved" : "",
                   item.post.question ? "Question" : "",
                   Text2.karma(item.post.karma) + " karma",
                   item.byActivity && item.post.comments > 0
                       ? Text2.count(item.post.comments, "comment", "comments") + ", last "
                         + Text2.relativeTime(item.post.lastComment, item.now)
                       : Text2.relativeTime(item.post.time, item.now),
                   !item.byActivity && item.post.comments > 0
                       ? Text2.count(item.post.comments, "comment", "comments") : "",
                   Text2.readingTime(item.post.minutes)]
                  .filter(function(s) { return s !== "" }).join(" · ")
        }
    }
}
