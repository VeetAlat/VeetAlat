import QtQuick 2.6
import Sailfish.Silica 1.0

// The posts of a query (a search, an author's posts), loading more at the
// end. Whoever uses it gives the header.
SilicaListView {
    id: list

    property var library
    property var query
    property string emptyText: "No posts found"

    model: query.model

    onContentYChanged: {
        if (count > 0 && contentHeight > 0 && contentY - originY + 2 * height > contentHeight
                && query.error === "") {
            query.loadMore()
        }
    }
    delegate: PostItem {
        width: list.width
        library: list.library
        post: list.query.posts[postId]
    }
    footer: Item {
        width: list.width
        height: Theme.itemSizeLarge
        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Small
            running: list.query.loadingMore
        }
        Label {
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.horizontalPageMargin
            visible: list.query.error !== "" && list.count > 0
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.errorColor
            text: list.query.error
        }
    }
    ViewPlaceholder {
        enabled: list.count === 0 && !list.query.loading && (list.query.error !== "" || list.query.fetched > 0)
        text: list.query.error !== "" ? list.query.error : list.emptyText
    }
    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: list.query.loading && list.count === 0
    }
    VerticalScrollDecorator { }
}
