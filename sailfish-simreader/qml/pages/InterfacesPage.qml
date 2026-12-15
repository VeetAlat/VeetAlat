import QtQuick 2.0
import Sailfish.Silica 1.0
import org.veetalat.simreader 1.0

// The raw ofono interface list each modem exposes. Useful for seeing what
// a particular phone offers — in particular whether an authentication
// interface (RUN GSM ALGORITHM / USIM AKA) is present, which a later
// version could use to fire test challenges at the card.
Page {
    id: page
    property SimReader reader

    function dump() {
        var out = ""
        var modems = reader.modems
        for (var i = 0; i < modems.length; i++) {
            out += modems[i].path + " (" + (modems[i].model || "?") + ")\n"
            var ifs = modems[i].interfaces
            for (var j = 0; j < ifs.length; j++)
                out += "  " + ifs[j] + "\n"
        }
        return out
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: "Copy all"
                onClicked: Clipboard.text = page.dump()
            }
            MenuItem {
                text: "Refresh"
                onClicked: page.reader.refresh()
            }
        }

        VerticalScrollDecorator {}

        Column {
            id: column
            width: page.width
            spacing: Theme.paddingSmall

            PageHeader { title: "D-Bus interfaces" }

            Repeater {
                model: page.reader.modems

                Column {
                    width: column.width
                    property var modem: modelData

                    SectionHeader { text: modem.path }

                    DetailItem {
                        label: "Model"
                        value: modem.model || "—"
                    }
                    DetailItem {
                        label: "Authentication"
                        value: modem.simAuth ? "available" : "not exposed"
                    }

                    Repeater {
                        model: modem.interfaces
                        Label {
                            x: Theme.horizontalPageMargin
                            width: column.width - 2 * x
                            wrapMode: Text.WrapAnywhere
                            font.pixelSize: Theme.fontSizeExtraSmall
                            font.family: "monospace"
                            color: /Auth/i.test(modelData) ? Theme.highlightColor
                                                           : Theme.secondaryColor
                            text: modelData
                        }
                    }
                }
            }

            Item { width: 1; height: Theme.paddingMedium }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: "If an authentication interface shows up here, a future "
                      + "version can run GSM/AKA challenges against the card "
                      + "(feed it a RAND, read back RES/CK/IK) without ever "
                      + "touching the Ki."
            }
        }
    }
}
