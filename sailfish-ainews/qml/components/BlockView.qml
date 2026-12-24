import QtQuick 2.6
import Sailfish.Silica 1.0
import "../js/text.js" as Text2

// Draws one block of a post or comment (see html.js for what they are).
Item {
    id: view

    property var block
    property real textScale: 1         // the reader's text size
    property real margin: Theme.horizontalPageMargin
    property bool shown: true          // false inside a closed fold
    property bool open: false          // a fold's title: is it open
    property real gap: Theme.paddingMedium

    signal linkTapped(string link)
    signal pictureTapped(string source, string caption)
    signal foldTapped()

    readonly property real textSize: Theme.fontSizeSmall * textScale
    readonly property int quoteDepth: block.q || 0
    readonly property int listDepth: block.ind || 0
    readonly property real quoteStep: Theme.paddingLarge
    readonly property real indent: quoteDepth * quoteStep + Math.max(0, listDepth - 1) * Theme.paddingLarge
                                   + (listDepth > 0 || block.t === "note" ? markerWidth : 0)
    readonly property real markerWidth: textSize * (block.t === "note" ? 2 : 1.6)
    readonly property real textWidth: width - 2 * margin - indent

    height: shown ? body.height + gap : 0
    visible: shown

    Repeater {
        model: view.quoteDepth
        delegate: Rectangle {
            x: view.margin + index * view.quoteStep
            width: Math.max(2, Theme.paddingSmall / 2)
            height: view.height
            color: Theme.rgba(Theme.highlightColor, 0.5)
        }
    }
    Label {
        visible: !!view.block.m
        x: view.margin + view.indent - view.markerWidth
        y: body.y
        font.pixelSize: view.textSize
        color: Theme.highlightColor
        text: view.block.m || ""
    }

    Loader {
        id: body
        x: view.margin + view.indent
        y: view.gap / 2
        width: view.textWidth
        active: view.shown
        sourceComponent: {
            switch (view.block.t) {
            case "h": return heading
            case "img": return picture
            case "table": return table
            case "code": return code
            case "math": return maths
            case "hr": return rule
            case "embed": return embed
            case "fold": return fold
            case "label": return label
            default: return paragraph
            }
        }
    }

    Component {
        id: paragraph
        Label {
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            font.pixelSize: view.block.t === "note" ? view.textSize * 0.88 : view.textSize
            lineHeight: 1.1
            color: view.quoteDepth > 0 ? Theme.secondaryHighlightColor : Theme.primaryColor
            linkColor: Theme.highlightColor
            text: Text2.styled(view.block.x, Theme.secondaryHighlightColor)
            onLinkActivated: view.linkTapped(link)
        }
    }
    Component {
        id: heading
        Label {
            topPadding: Theme.paddingMedium
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            font.pixelSize: view.textSize * (view.block.l <= 1 ? 1.35 : view.block.l === 2 ? 1.2 : 1.05)
            font.family: Theme.fontFamilyHeading
            font.bold: view.block.l >= 3
            color: Theme.highlightColor
            linkColor: Theme.highlightColor
            text: Text2.styled(view.block.x, Theme.highlightColor)
            onLinkActivated: view.linkTapped(link)
        }
    }
    Component {
        id: code
        Rectangle {
            height: codeText.height + 2 * Theme.paddingMedium
            radius: Theme.paddingSmall
            color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)
            SilicaFlickable {
                id: codeFlick
                anchors { fill: parent; margins: Theme.paddingMedium }
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                contentWidth: codeText.width
                contentHeight: height
                Label {
                    id: codeText
                    textFormat: Text.PlainText
                    font.family: "monospace"
                    font.pixelSize: view.textSize * 0.8
                    color: Theme.primaryColor
                    text: view.block.x
                }
            }
            HorizontalScrollDecorator { flickable: codeFlick }
        }
    }
    Component {
        id: maths
        Label {
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            font.pixelSize: view.textSize
            color: Theme.highlightColor
            text: view.block.x
        }
    }
    Component {
        id: rule
        Item {
            height: Theme.paddingLarge
            Separator {
                anchors.centerIn: parent
                width: parent.width * 0.5
                horizontalAlignment: Qt.AlignHCenter
                color: Theme.primaryColor
            }
        }
    }
    Component {
        id: label
        Label {
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            font.pixelSize: view.textSize * 0.8
            font.italic: true
            color: Theme.secondaryHighlightColor
            text: view.block.x
        }
    }
    Component {
        id: fold
        BackgroundItem {
            height: Math.max(Theme.itemSizeExtraSmall, foldTitle.height + 2 * Theme.paddingSmall)
            onClicked: view.foldTapped()
            Rectangle {
                anchors.fill: parent
                radius: Theme.paddingSmall
                color: Theme.rgba(Theme.primaryColor, 0.06)
            }
            Label {
                id: foldSign
                anchors { left: parent.left; leftMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                font.pixelSize: view.textSize
                font.bold: true
                color: Theme.highlightColor
                text: view.open ? "−" : "+"
            }
            Label {
                id: foldTitle
                anchors {
                    left: foldSign.right; leftMargin: Theme.paddingMedium
                    right: parent.right; rightMargin: Theme.paddingMedium
                    verticalCenter: parent.verticalCenter
                }
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                font.pixelSize: view.textSize
                color: Theme.highlightColor
                linkColor: Theme.highlightColor
                text: Text2.styled(view.block.x, Theme.highlightColor)
            }
        }
    }
    Component {
        id: embed
        BackgroundItem {
            height: embedText.height + 2 * Theme.paddingMedium
            enabled: !!view.block.src
            onClicked: view.linkTapped(view.block.src)
            Rectangle {
                anchors.fill: parent
                radius: Theme.paddingSmall
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)
            }
            Label {
                id: embedText
                anchors.verticalCenter: parent.verticalCenter
                x: Theme.paddingMedium
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: view.textSize * 0.88
                color: view.block.src ? Theme.highlightColor : Theme.secondaryHighlightColor
                text: view.block.x + (view.block.src ? ". Tap to open it in the browser." : ".")
            }
        }
    }
    Component {
        id: picture
        Column {
            id: pictureColumn
            spacing: Theme.paddingSmall
            Item {
                width: parent.width
                // A guess while it loads, then the picture's own shape.
                height: image.status === Image.Ready ? image.height
                        : image.status === Image.Error ? failed.height + Theme.paddingLarge : width * 0.56

                Rectangle {
                    anchors.fill: parent
                    visible: image.status !== Image.Ready
                    radius: Theme.paddingSmall
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)
                }
                BusyIndicator {
                    anchors.centerIn: parent
                    size: BusyIndicatorSize.Small
                    running: image.status === Image.Loading
                }
                Label {
                    id: failed
                    anchors.centerIn: parent
                    width: parent.width - 2 * Theme.paddingMedium
                    visible: image.status === Image.Error
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                    text: (view.block.alt ? view.block.alt + "\n" : "")
                          + "The picture didn't load. Tap to open it in the browser."
                }
                Image {
                    id: image
                    // Small pictures (icons, tiny charts) aren't blown up.
                    readonly property real shownWidth: status !== Image.Ready ? parent.width
                        : Math.min(parent.width, implicitWidth * 2.5)
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: shownWidth
                    height: status === Image.Ready && implicitWidth > 0
                            ? shownWidth * implicitHeight / implicitWidth : 0
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: Math.round(pictureColumn.width)
                    smooth: true
                    source: view.block.src
                }
                // Many figures are dark lines on nothing: give them paper.
                Rectangle {
                    z: -1
                    anchors.fill: image
                    visible: image.status === Image.Ready
                    color: "white"
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: image.status === Image.Ready || image.status === Image.Error
                    onClicked: {
                        if (image.status === Image.Error) view.linkTapped(view.block.src)
                        else view.pictureTapped(view.block.src, view.block.cap || "")
                    }
                }
            }
            Caption {
                styled: view.block.cap || ""
                textSize: view.textSize * 0.8
                onLinkTapped: view.linkTapped(link)
            }
        }
    }
    Component {
        id: table
        Column {
            id: tableColumn
            readonly property real letter: view.textSize * 0.8 * 0.56
            readonly property real cellPadding: Theme.paddingSmall
            readonly property real natural: {
                var sum = 0
                for (var i = 0; i < view.block.w.length; i++) sum += view.block.w[i] * letter + 2 * cellPadding
                return sum
            }
            readonly property real stretch: Math.max(1, width / Math.max(1, natural))
            spacing: Theme.paddingSmall

            SilicaFlickable {
                id: tableFlick
                width: parent.width
                height: rows.height
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                contentWidth: rows.width
                contentHeight: height

                Column {
                    id: rows
                    Repeater {
                        model: view.block.rows
                        delegate: Item {
                            id: tableRow
                            readonly property var cells: modelData
                            readonly property bool isHead: view.block.head === true && index === 0
                            width: cellRow.width
                            height: cellRow.height

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.rgba(Theme.highlightBackgroundColor,
                                                  tableRow.isHead ? 0.25 : index % 2 ? 0.1 : 0.04)
                            }
                            Row {
                                id: cellRow
                                Repeater {
                                    model: tableRow.cells
                                    delegate: Label {
                                        width: (view.block.w[index] * tableColumn.letter
                                                + 2 * tableColumn.cellPadding) * tableColumn.stretch
                                        leftPadding: tableColumn.cellPadding
                                        rightPadding: tableColumn.cellPadding
                                        topPadding: Theme.paddingSmall / 2
                                        bottomPadding: Theme.paddingSmall / 2
                                        wrapMode: Text.Wrap
                                        textFormat: Text.StyledText
                                        font.pixelSize: view.textSize * 0.8
                                        font.bold: tableRow.isHead
                                        color: Theme.primaryColor
                                        linkColor: Theme.highlightColor
                                        text: Text2.styled(modelData, Theme.secondaryHighlightColor)
                                        onLinkActivated: view.linkTapped(link)
                                    }
                                }
                            }
                        }
                    }
                }
                HorizontalScrollDecorator { flickable: tableFlick }
            }
            Caption {
                styled: view.block.cap || ""
                textSize: view.textSize * 0.8
                onLinkTapped: view.linkTapped(link)
            }
        }
    }
}
