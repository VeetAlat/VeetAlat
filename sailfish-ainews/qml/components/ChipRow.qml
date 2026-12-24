import QtQuick 2.6
import Sailfish.Silica 1.0

// A row of equally wide choices: [{ key, name }].
Row {
    id: row

    property var choices: []
    property string selected
    signal chosen(string key)

    x: Theme.horizontalPageMargin
    width: parent ? parent.width - 2 * x : 0
    spacing: Theme.paddingSmall

    Repeater {
        model: row.choices
        delegate: Chip {
            width: (row.width - (row.choices.length - 1) * row.spacing) / row.choices.length
            text: modelData.name
            selected: modelData.key === row.selected
            onClicked: row.chosen(modelData.key)
        }
    }
}
