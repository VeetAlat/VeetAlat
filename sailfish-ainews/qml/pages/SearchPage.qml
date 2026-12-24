import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/forums.js" as Forums

// Search the posts of either forum, best matches first.
Page {
    id: page

    property var library
    property string forumKey: "lw"
    property string words
    readonly property alias query: searchQuery

    allowedOrientations: Orientation.All

    function search(text) {
        words = text.replace(/^\s+|\s+$/g, "")
        if (words !== "") searchQuery.refresh()
    }
    function searchIn(key) {
        forumKey = key
        if (words !== "") searchQuery.refresh()
    }

    PostQuery {
        id: searchQuery
        library: page.library
        forumKey: page.forumKey
        makeRequest: function(offset) {
            return page.words === "" ? "" : Forums.searchRequest(page.words, offset)
        }
    }

    // Above the list, not in its header: the field keeps the keyboard while
    // the results change.
    Column {
        id: top
        width: parent.width
        z: 1
        PageHeader { title: "Search" }
        SearchField {
            id: field
            width: parent.width
            placeholderText: "Corrigibility, scaling laws…"
            inputMethodHints: Qt.ImhNoPredictiveText
            EnterKey.enabled: text.length > 0
            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: {
                focus = false
                page.search(text)
            }
            Component.onCompleted: forceActiveFocus()
        }
        ChipRow {
            choices: [{ key: "lw", name: "LessWrong" }, { key: "af", name: "Alignment Forum" }]
            selected: page.forumKey
            onChosen: page.searchIn(key)
        }
        Item { width: 1; height: Theme.paddingMedium }
    }
    QueryView {
        anchors {
            top: top.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        library: page.library
        query: searchQuery
    }
}
