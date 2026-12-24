import QtQuick 2.6
import Sailfish.Silica 1.0
import "../js/text.js" as Text2

// The words under a picture or table.
Label {
    property string styled
    property real textSize: Theme.fontSizeExtraSmall
    signal linkTapped(string link)

    width: parent.width
    visible: styled !== ""
    wrapMode: Text.Wrap
    textFormat: Text.StyledText
    font.pixelSize: textSize
    color: Theme.secondaryColor
    linkColor: Theme.highlightColor
    text: Text2.styled(styled, Theme.secondaryHighlightColor)
    onLinkActivated: linkTapped(link)
}
