import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Posts saved for later, kept whole on the phone.
Page {
    id: page

    property var library
    property var saved: []

    allowedOrientations: Orientation.All

    // Read again on every visit: one may have been removed on its own page.
    function reload() { saved = library.savedPosts() }
    onStatusChanged: if (status === PageStatus.Activating) reload()
    Component.onCompleted: reload()

    SilicaListView {
        id: list
        anchors.fill: parent
        model: page.saved
        header: PageHeader {
            title: "Saved posts"
            description: page.saved.length > 0 ? "Readable offline, newest first" : ""
        }
        delegate: PostItem {
            width: list.width
            library: page.library
            post: modelData.post
        }
        ViewPlaceholder {
            enabled: page.saved.length === 0
            text: "Nothing saved yet"
            hintText: "Press and hold a post to save it"
        }
        VerticalScrollDecorator { }
    }
}
