import QtQuick 2.6
import Sailfish.Silica 1.0

// A comment's text, block by block.
Column {
    id: text

    property var comment
    property var library
    property bool active: true
    property var openFolds: ({})
    property int foldRevision: 0

    function isShown(block) {
        if (!block.f) return true
        for (var i = 0; i < block.f.length; i++) if (openFolds[block.f[i]] !== true) return false
        return true
    }
    function follow(link) {
        // Footnotes are at the end of the comment, in sight.
        if (link.charAt(0) !== "#") library.follow(link)
    }

    Repeater {
        model: text.active ? text.comment.blocks : []
        delegate: BlockView {
            width: text.width
            margin: Theme.paddingMedium
            gap: Theme.paddingSmall
            block: modelData
            textScale: text.library.textScale * 0.94
            shown: text.foldRevision >= 0 && text.isShown(modelData)
            open: text.foldRevision >= 0 && text.openFolds[modelData.n] === true
            onLinkTapped: text.follow(link)
            onFoldTapped: {
                text.openFolds[modelData.n] = text.openFolds[modelData.n] !== true
                text.foldRevision++
            }
            onPictureTapped: text.library.pages.push(Qt.resolvedUrl("../pages/PicturePage.qml"),
                                                     { library: text.library, source: source, caption: caption })
        }
    }
}
