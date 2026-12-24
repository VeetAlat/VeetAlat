import QtQuick 2.6
import Sailfish.Silica 1.0

// A post's headings; tapping one goes there.
Page {
    id: page

    property var headings: []        // [{ index, level, text }]
    signal chosen(int index)

    // Posts start their headings at any level.
    readonly property int topLevel: headings.reduce(function(least, h) { return Math.min(least, h.level) }, 6)

    allowedOrientations: Orientation.All

    SilicaListView {
        id: list
        anchors.fill: parent
        model: page.headings
        header: PageHeader { title: "Contents" }
        delegate: BackgroundItem {
            id: item
            width: list.width
            height: Math.max(Theme.itemSizeExtraSmall, label.height + 2 * Theme.paddingSmall)
            onClicked: {
                page.chosen(modelData.index)
                pageStack.pop()
            }
            Label {
                id: label
                x: Theme.horizontalPageMargin + Math.min(3, modelData.level - page.topLevel) * Theme.paddingLarge
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: modelData.level === page.topLevel ? Theme.fontSizeMedium : Theme.fontSizeSmall
                color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
                text: modelData.text
            }
        }
        VerticalScrollDecorator { }
    }
}
