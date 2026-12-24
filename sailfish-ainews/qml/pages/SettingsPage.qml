import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page

    property var library
    property bool cleared: false

    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: "Settings" }

            SectionHeader { text: "Reading" }
            ComboBox {
                id: sizes
                width: parent.width
                label: "Text size"
                currentIndex: page.library.textSize
                menu: ContextMenu {
                    Repeater {
                        model: page.library.textSizes
                        delegate: MenuItem {
                            text: modelData.name
                            onClicked: page.library.setTextSize(index)
                        }
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall * page.library.textScale
                color: Theme.secondaryHighlightColor
                text: "This is how the text of posts looks. Comments are a touch smaller."
            }

            SectionHeader { text: "Lists" }
            TextSwitch {
                width: parent.width
                text: "Show the opening lines"
                description: "Two lines of each unread post under its headline"
                automaticCheck: false
                checked: page.library.previews
                onClicked: page.library.setPreviews(!page.library.previews)
            }
            TextSwitch {
                width: parent.width
                text: "Only posts about AI from LessWrong"
                description: "LessWrong also writes about reasoning, science and life. "
                             + "The Alignment Forum is all AI."
                automaticCheck: false
                checked: page.library.aiOnly
                onClicked: page.library.setAiOnly(!page.library.aiOnly)
            }

            SectionHeader { text: "On this phone" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: "The latest lists, the last 60 posts you opened and up to 60 MB of their "
                      + "pictures are kept, so the app opens at once and works offline. Saved "
                      + "posts stay until you remove them."
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                enabled: !page.cleared
                text: page.cleared ? "Deleted" : "Delete all but saved posts"
                onClicked: {
                    page.library.clearDownloads()
                    page.cleared = true
                }
            }
        }
        VerticalScrollDecorator { }
    }
}
