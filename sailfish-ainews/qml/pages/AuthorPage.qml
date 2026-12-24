import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/forums.js" as Forums

// Everything one writer has posted, newest first.
Page {
    id: page

    property var library
    property string authorId
    property string name
    readonly property alias query: authorQuery

    allowedOrientations: Orientation.All

    PostQuery {
        id: authorQuery
        library: page.library
        makeRequest: function(offset) { return Forums.authorRequest(page.authorId, offset) }
    }
    Component.onCompleted: authorQuery.refresh()

    QueryView {
        anchors.fill: parent
        library: page.library
        query: authorQuery
        emptyText: "No posts"
        header: PageHeader {
            title: page.name
            description: "Posts, newest first"
        }
        PullDownMenu {
            busy: authorQuery.loading
            MenuItem {
                text: "Refresh"
                onClicked: authorQuery.refresh()
            }
        }
    }
}
