import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/text.js" as Text2

// One whole post: its text, pictures, tables, formulas and footnotes, with
// the discussion a tap away. Remembers how far you had read.
Page {
    id: page

    property var library
    property var post                 // as in the list; filled in when it loads
    property var article: null        // { blocks, notes } from html.js
    property bool loading: false
    property string error: ""

    allowedOrientations: Orientation.All

    // ---- Loading ----
    function load(fresh) {
        var kept = library.kept(post.id)
        if (kept && kept.article && !fresh) {
            show(kept.article, kept.place)
            return
        }
        error = ""
        loading = true
        library.loadPost(post.id)
    }
    function show(newArticle, place) {
        loading = false
        error = ""
        openFolds = ({})
        article = newArticle
        if (place > 0 && place < newArticle.blocks.length) {
            _goTo = place
            goSoon.restart()
        }
    }
    Connections {
        target: page.library
        onPostReady: {
            if (id !== page.post.id) return
            page.post = post
            if (page._marked) page.library.markOpened(post)
            page.show(article, page.article ? page.placeNow() : 0)
        }
        onPostFailed: {
            if (id !== page.post.id) return
            page.loading = false
            page.error = message
        }
    }
    property bool _marked: false
    Component.onCompleted: {
        library.markOpened(post)
        _marked = true
        load(false)
    }

    // ---- Places in the text ----
    property int _goTo: -1
    Timer {
        // After the list has laid out its new contents.
        id: goSoon
        interval: 50
        onTriggered: {
            list.goTo(page._goTo)
            page._goTo = -1
        }
    }
    function goTo(index) {
        openFoldsOf(index)
        list.goTo(index)
    }
    // The block at the top of the screen; 0 at the start and at the very end
    // (a post read to its end opens from the start next time).
    function placeNow() {
        if (!article || list.atYBeginning || list.atYEnd) return 0
        return Math.max(0, list.indexAt(list.width / 2, list.contentY + Theme.paddingLarge))
    }
    function keepPlace() {
        if (article && _goTo < 0) library.setPlace(post.id, placeNow())
    }
    onStatusChanged: if (status === PageStatus.Deactivating) keepPlace()
    Connections {
        target: Qt.application
        onActiveChanged: if (!Qt.application.active) page.keepPlace()
    }

    // ---- Folded sections ----
    property var openFolds: ({})
    property int foldRevision: 0
    function isShown(block) {
        if (!block.f) return true
        for (var i = 0; i < block.f.length; i++) {
            if (openFolds[block.f[i]] !== true) return false
        }
        return true
    }
    function toggleFold(n) {
        openFolds[n] = openFolds[n] !== true
        foldRevision++
    }
    function openFoldsOf(index) {
        var inside = article.blocks[index].f || []
        for (var i = 0; i < inside.length; i++) openFolds[inside[i]] = true
        if (inside.length > 0) foldRevision++
    }

    // ---- Links ----
    function follow(link) {
        if (link.charAt(0) !== "#") { library.follow(link); return }
        var name = link.substr(1)
        if (article.notes.hasOwnProperty(name)) {
            notePanel.show(article.notes[name])
            return
        }
        for (var i = 0; i < article.blocks.length; i++) {
            if (article.blocks[i].id === name) { goTo(i); return }
        }
    }

    readonly property var headings: {
        var out = []
        for (var i = 0; article && i < article.blocks.length; i++) {
            var b = article.blocks[i]
            if (b.t === "h") out.push({ index: i, level: b.l, text: Text2.plain(b.x) })
        }
        return out
    }
    readonly property bool saved: library.revision >= 0 && library.isSaved(post.id)

    function openContents() {
        var contents = pageStack.push(Qt.resolvedUrl("ContentsPage.qml"), { headings: page.headings })
        contents.chosen.connect(function(index) { page.goTo(index) })
        return contents
    }

    TopList {
        id: list
        anchors.fill: parent
        model: page.article ? page.article.blocks : []
        cacheBuffer: height      // a screenful ahead, so pictures are there in time

        PullDownMenu {
            busy: page.loading
            MenuItem {
                text: "Open in the browser"
                onClicked: page.library.browse(page.post.page)
            }
            MenuItem {
                text: "Copy link"
                onClicked: Clipboard.text = page.post.page
            }
            MenuItem {
                text: "Load again"
                visible: !page.loading
                onClicked: page.load(true)
            }
            MenuItem {
                text: page.saved ? "Remove from saved" : "Save for offline reading"
                onClicked: page.library.toggleSaved(page.post)
            }
            MenuItem {
                text: "Contents"
                visible: page.headings.length > 1
                onClicked: page.openContents()
            }
            MenuItem {
                text: "Comments (" + page.post.comments + ")"
                onClicked: page.library.openComments(page.post)
            }
        }

        header: Column {
            width: list.width
            spacing: Theme.paddingMedium
            bottomPadding: Theme.paddingMedium

            PageHeader {
                // Alignment Forum posts are on LessWrong too: name the one
                // the post was found on.
                title: (page.post.tab || (page.post.af ? "af" : "lw")) === "af" ? "Alignment Forum" : "LessWrong"
                description: Text2.relativeTime(page.post.time, Date.now())
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Theme.fontSizeExtraLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                text: page.post.title
            }
            BackgroundItem {
                width: parent.width
                height: byline.height + 2 * Theme.paddingSmall
                enabled: page.post.authorId !== ""
                onClicked: page.library.openAuthor(page.post.authorId, page.post.author)
                Column {
                    id: byline
                    x: Theme.horizontalPageMargin
                    y: Theme.paddingSmall
                    width: parent.width - 2 * x
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.primaryColor
                        text: Text2.authors(page.post)
                    }
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                        text: [Text2.karma(page.post.karma) + " karma"
                                   + (page.post.af ? " (" + Text2.karma(page.post.afKarma) + " on the Alignment Forum)" : ""),
                               Text2.count(page.post.comments, "comment", "comments"),
                               Text2.readingTime(page.post.minutes),
                               page.post.curated ? "Curated" : ""]
                              .filter(function(s) { return s !== "" }).join(" · ")
                    }
                }
            }
            // A linkpost: the text is also, or only, somewhere else.
            BackgroundItem {
                width: parent.width
                height: linkLabel.height + 2 * Theme.paddingMedium
                visible: page.post.link !== ""
                onClicked: page.library.browse(page.post.link)
                Label {
                    id: linkLabel
                    x: Theme.horizontalPageMargin
                    y: Theme.paddingMedium
                    width: parent.width - 2 * x
                    truncationMode: TruncationMode.Fade
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.highlightColor
                    text: "Originally at " + Text2.host(page.post.link)
                }
            }
        }

        delegate: BlockView {
            width: list.width
            block: modelData
            textScale: page.library.textScale
            shown: page.foldRevision >= 0 && page.isShown(modelData)
            open: page.foldRevision >= 0 && page.openFolds[modelData.n] === true
            onLinkTapped: page.follow(link)
            onFoldTapped: page.toggleFold(modelData.n)
            onPictureTapped: pageStack.push(Qt.resolvedUrl("PicturePage.qml"),
                                            { library: page.library, source: source, caption: caption })
        }

        footer: Column {
            width: list.width
            spacing: Theme.paddingLarge
            topPadding: Theme.paddingLarge
            bottomPadding: Theme.paddingLarge * 2

            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Large
                running: page.loading && !page.article
                visible: running
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text !== ""
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: page.error !== "" ? Theme.errorColor : Theme.secondaryHighlightColor
                text: page.error !== "" ? page.error + " Pull down to load it again."
                      : page.article && page.article.blocks.length === 0
                        ? (page.post.link !== "" ? "This post is only a link. Its text is at the address above."
                                                 : "This post has no text.") : ""
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !page.loading
                text: page.post.comments > 0 ? "Read the comments (" + page.post.comments + ")" : "Comments"
                onClicked: page.library.openComments(page.post)
            }
        }

        VerticalScrollDecorator { }
    }

    // A footnote, shown over the text without losing your place.
    DockedPanel {
        id: notePanel

        function show(styled) {
            noteLabel.text = Text2.styled(styled, Theme.secondaryHighlightColor)
            noteFlick.contentY = 0
            open = true
        }

        width: page.width
        height: Math.min(page.height * 0.6, noteLabel.height + 2 * Theme.paddingLarge)
        dock: Dock.Bottom

        Rectangle {
            anchors.fill: parent
            color: Theme.rgba(Theme.overlayBackgroundColor, 0.92)
        }
        SilicaFlickable {
            id: noteFlick
            anchors.fill: parent
            clip: true
            contentHeight: noteLabel.height + 2 * Theme.paddingLarge
            MouseArea {
                anchors.fill: parent
                onClicked: notePanel.open = false
            }
            Label {
                id: noteLabel
                x: Theme.horizontalPageMargin
                y: Theme.paddingLarge
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                font.pixelSize: Theme.fontSizeSmall * page.library.textScale
                color: Theme.primaryColor
                linkColor: Theme.highlightColor
                onLinkActivated: {
                    notePanel.open = false
                    page.follow(link)
                }
            }
            VerticalScrollDecorator { }
        }
    }
}
