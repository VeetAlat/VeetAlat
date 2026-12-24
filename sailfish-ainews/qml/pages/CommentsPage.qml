import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/text.js" as Text2
import "../js/threads.js" as Threads

// A post's whole discussion, in threads. Tap a comment's top line to fold
// it away with its replies; press and hold it for more.
Page {
    id: page

    property var library
    property var post
    property string focusId           // a comment to go to (from a link)
    property string sort: "top"
    property var comments: null       // from threads.js, once loaded
    property var rows: []             // in reading order, see orderThread()
    property bool loading: false
    property string error: ""

    allowedOrientations: Orientation.All

    function load(fresh) {
        var known = fresh ? null : library.commentsOf(post.id)
        if (known) { show(known); return }
        error = ""
        loading = true
        library.loadComments(post.id)
    }
    function show(newComments) {
        loading = false
        error = ""
        comments = newComments
        arrange()
    }
    function arrange() {
        rows = Threads.orderThread(comments, sort)
        if (focusId === "") return
        for (var i = 0; i < rows.length; i++) {
            if (rows[i].comment.id === focusId) {
                _goTo = i
                goSoon.restart()
            }
        }
    }
    function sortBy(key) {
        sort = key
        focusId = ""
        if (comments) arrange()
        list.toTop()
    }
    property int _goTo: -1
    Timer {
        id: goSoon
        interval: 50
        onTriggered: list.goTo(page._goTo)
    }
    Connections {
        target: page.library
        onCommentsReady: if (id === page.post.id) page.show(comments)
        onCommentsFailed: {
            if (id !== page.post.id) return
            page.loading = false
            page.error = message
        }
    }
    Component.onCompleted: load(false)

    // ---- Folding threads away ----
    property var folded: ({})
    property int foldRevision: 0
    function toggle(id) {
        folded[id] = folded[id] !== true
        foldRevision++
    }
    function isShown(row) {
        for (var i = 0; i < row.above.length; i++) if (folded[row.above[i]] === true) return false
        return true
    }

    TopList {
        id: list
        anchors.fill: parent
        model: page.rows
        cacheBuffer: height

        PullDownMenu {
            busy: page.loading
            MenuItem {
                text: "Open in the browser"
                onClicked: page.library.browse(page.post.page + "#comments")
            }
            MenuItem {
                text: "Refresh"
                onClicked: page.load(true)
            }
            MenuItem {
                text: "Read the post"
                // Opened from a link, there is no post page underneath.
                visible: page.focusId !== ""
                onClicked: page.library.openPost(page.post)
            }
        }

        header: Column {
            width: list.width
            spacing: Theme.paddingSmall
            bottomPadding: Theme.paddingMedium

            PageHeader {
                title: page.comments ? Text2.count(page.rows.length, "comment", "comments") : "Comments"
                description: page.post.title
            }
            ChipRow {
                visible: page.rows.length > 1
                choices: [{ key: "top", name: "Top" }, { key: "new", name: "New" }, { key: "old", name: "Oldest" }]
                selected: page.sort
                onChosen: page.sortBy(key)
            }
        }

        delegate: Item {
            id: row

            readonly property var comment: modelData.comment
            readonly property bool isFolded: page.foldRevision >= 0 && page.folded[comment.id] === true
            readonly property bool shown: page.foldRevision >= 0 && page.isShown(modelData)
            readonly property int depth: Math.min(6, modelData.depth)
            readonly property real edge: Theme.horizontalPageMargin * 0.6 + depth * Theme.paddingMedium

            width: list.width
            height: shown ? content.height + (modelData.depth === 0 ? Theme.paddingMedium : 0) : 0
            visible: shown

            Rectangle {
                anchors.fill: parent
                visible: row.comment.id === page.focusId
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.18)
            }
            // How deep the reply is, line by line.
            Repeater {
                model: row.depth + 1
                delegate: Rectangle {
                    x: Theme.horizontalPageMargin * 0.6 + index * Theme.paddingMedium
                    width: Math.max(2, Theme.paddingSmall / 3)
                    height: content.height
                    color: Theme.rgba(Theme.highlightColor, index === row.depth ? 0.7 : 0.2)
                }
            }

            Column {
                id: content
                x: row.edge
                width: parent.width - x
                bottomPadding: row.isFolded ? 0 : Theme.paddingSmall

                ListItem {
                    id: top
                    width: parent.width
                    contentHeight: topLabel.height + 2 * Theme.paddingSmall
                    onClicked: page.toggle(row.comment.id)
                    menu: ContextMenu {
                        MenuItem {
                            text: "Posts by " + row.comment.author
                            visible: row.comment.authorId !== ""
                            onClicked: page.library.openAuthor(row.comment.authorId, row.comment.author)
                        }
                        MenuItem {
                            text: "Copy link"
                            onClicked: Clipboard.text = page.post.page + "?commentId=" + row.comment.id
                        }
                        MenuItem {
                            text: "Open in the browser"
                            onClicked: page.library.browse(page.post.page + "?commentId=" + row.comment.id)
                        }
                    }
                    Label {
                        id: topLabel
                        x: Theme.paddingMedium
                        y: Theme.paddingSmall
                        width: parent.width - x - Theme.horizontalPageMargin
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: top.highlighted ? Theme.highlightColor : Theme.secondaryHighlightColor
                        text: [(row.isFolded ? "+ " : "") + (row.comment.answer ? "Answer by " : "")
                                   + (row.comment.author || "[deleted]"),
                               row.comment.authorId !== "" && row.comment.authorId === page.post.authorId
                                   ? "wrote the post" : "",
                               row.comment.deleted ? "" : Text2.karma(row.comment.karma) + " karma",
                               Text2.relativeTime(row.comment.time, Date.now()),
                               row.comment.af ? "AF" : "",
                               row.isFolded && modelData.replies > 0
                                   ? Text2.count(modelData.replies, "reply", "replies") : ""]
                              .filter(function(s) { return s !== "" }).join(" · ")
                    }
                }
                Label {
                    x: Theme.paddingMedium
                    visible: !row.isFolded && (row.comment.deleted || row.comment.retracted)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    font.italic: true
                    color: Theme.secondaryColor
                    text: row.comment.deleted ? "This comment was deleted." : "The writer took this back."
                }
                CommentText {
                    width: parent.width
                    visible: !row.isFolded
                    active: row.shown && !row.isFolded
                    comment: row.comment
                    library: page.library
                }
            }
        }

        footer: Column {
            width: list.width
            topPadding: Theme.paddingLarge
            bottomPadding: Theme.paddingLarge * 2
            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Large
                running: page.loading && page.rows.length === 0
                visible: running
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text !== ""
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeSmall
                color: page.error !== "" ? Theme.errorColor : Theme.secondaryHighlightColor
                text: page.error !== "" ? page.error + " Pull down to try again."
                      : page.comments && page.rows.length === 0 ? "No comments yet." : ""
            }
        }

        VerticalScrollDecorator { }
    }
}
