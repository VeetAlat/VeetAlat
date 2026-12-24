import QtQuick 2.6
import Sailfish.Silica 1.0

// A list that stays at its very top until it is scrolled away. Headers here
// change height as things load, and a list's header grows upwards: without
// this, a page would open with its title cut off.
SilicaListView {
    id: list

    readonly property bool atTop: atYBeginning
    property bool stickToTop: true

    onMovementEnded: stickToTop = atYBeginning
    onOriginYChanged: if (stickToTop && !moving) contentY = originY

    function toTop() {
        stickToTop = true
        contentY = originY
    }
    function goTo(index) {
        stickToTop = false
        positionViewAtIndex(index, ListView.Beginning)
    }
}
