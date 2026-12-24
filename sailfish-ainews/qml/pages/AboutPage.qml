import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../js/about.js" as About

Page {
    id: page

    property var library
    readonly property string author: About.AUTHOR
    readonly property string openReposUrl: About.OPENREPOS_URL

    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: "AI News"
                description: "Version " + About.VERSION
            }
            Paragraph {
                color: Theme.highlightColor
                text: "Two forums where people think hard about AI, a tab for each: LessWrong and "
                      + "the AI Alignment Forum. Fewer hot takes, more footnotes."
            }

            SectionHeader { text: "Unofficial" }
            Paragraph {
                text: "This app isn't made by or affiliated with LessWrong or the AI Alignment "
                      + "Forum. It reads both through their own open interface. Posts and "
                      + "comments belong to the people who wrote them. To vote or comment, open "
                      + "the post in the browser."
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                text: "lesswrong.com"
                onClicked: page.library.browse("https://www.lesswrong.com")
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                text: "alignmentforum.org"
                onClicked: page.library.browse("https://www.alignmentforum.org")
            }

            SectionHeader { text: "Made with AI-assisted tools" }
            Paragraph {
                text: "This app has been created using AI generated code (Claude code)."
            }

            SectionHeader { text: "Private" }
            Paragraph {
                text: "No account, no tracking and no servers of its own. The app talks to the two "
                      + "forums, and to the sites that hold the pictures in their posts. What you "
                      + "read, save and search is kept only on your phone."
            }

            Item { width: 1; height: Theme.paddingLarge }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                font.pixelSize: Theme.fontSizeLarge
                color: Theme.highlightColor
                text: "Made by " + page.author
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                text: "More from me"
                onClicked: page.library.browse(page.openReposUrl)
            }
        }
        VerticalScrollDecorator { }
    }
}
