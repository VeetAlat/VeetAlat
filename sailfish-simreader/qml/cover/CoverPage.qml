import QtQuick 2.0
import Sailfish.Silica 1.0
import org.veetalat.simreader 1.0

CoverBackground {
    id: cover
    property SimReader reader

    // The first modem with a SIM present, if any.
    function firstSim() {
        if (!reader)
            return null
        var modems = reader.modems
        for (var i = 0; i < modems.length; i++)
            if (modems[i].present)
                return modems[i]
        return modems.length > 0 ? modems[0] : null
    }

    // Pulls a labelled value back out of the display groups for the cover.
    function field(modem, re) {
        if (!modem || !modem.groups)
            return ""
        for (var g = 0; g < modem.groups.length; g++) {
            var rows = modem.groups[g].rows
            for (var r = 0; r < rows.length; r++)
                if (re.test(rows[r].label))
                    return rows[r].value
        }
        return ""
    }

    Column {
        anchors {
            left: parent.left; right: parent.right
            verticalCenter: parent.verticalCenter
            margins: Theme.paddingLarge
        }
        spacing: Theme.paddingSmall

        Label {
            width: parent.width
            font.pixelSize: Theme.fontSizeLarge
            color: Theme.highlightColor
            text: "SIM Reader"
        }

        Label {
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.primaryColor
            property var m: cover.firstSim()
            text: {
                if (!reader || !reader.ofonoPresent)
                    return "no ofono"
                if (!m || !m.present)
                    return "No SIM"
                var op = cover.field(m, /Operator|provider/)
                return op !== "" ? op : "SIM present"
            }
        }

        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            font.family: "monospace"
            color: Theme.secondaryColor
            property var m: cover.firstSim()
            text: m ? cover.field(m, /^IMSI$/) : ""
            visible: text !== ""
        }
    }

    CoverActionList {
        CoverAction {
            iconSource: "image://theme/icon-cover-refresh"
            onTriggered: if (cover.reader) cover.reader.refresh()
        }
    }
}
