import QtQuick 2.6
import Sailfish.Silica 1.0

// A paragraph of the app's own words.
Label {
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * x
    wrapMode: Text.Wrap
    font.pixelSize: Theme.fontSizeSmall
    color: Theme.secondaryHighlightColor
}
