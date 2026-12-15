import QtQuick 2.0
import Sailfish.Silica 1.0
import org.veetalat.simreader 1.0

// Shows every SIM the phone has, with the identifiers decoded. Read-only:
// it changes nothing on the card.
Page {
    id: page

    property SimReader reader
    // Hide identifiers for screenshots. Off by default — it's your own SIM.
    property bool masked: false
    property string note: ""

    allowedOrientations: Orientation.All

    // Masks the middle of an identifier, keeping the ends, when masking is on.
    function shown(label, value) {
        if (!masked || value.length < 7)
            return value
        var id = /IMSI|ICCID|MSISDN|MSIN|IMEI|phone number/i.test(label)
        if (!id)
            return value
        return value.substr(0, 4) + "…" + value.substr(value.length - 2)
    }

    function copy(value) {
        Clipboard.text = value
        page.note = "Copied to clipboard"
        noteClear.restart()
    }

    Timer { id: noteClear; interval: 1800; onTriggered: page.note = "" }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: "About"
                onClicked: pageStack.push(Qt.resolvedUrl("AboutPage.qml"))
            }
            MenuItem {
                text: "D-Bus interfaces"
                onClicked: pageStack.push(Qt.resolvedUrl("InterfacesPage.qml"), { reader: page.reader })
            }
            MenuItem {
                text: page.masked ? "Show identifiers" : "Hide identifiers"
                onClicked: page.masked = !page.masked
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
            spacing: Theme.paddingMedium

            PageHeader { title: "SIM Reader" }

            Label {
                visible: page.note !== ""
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: page.note
            }

            // Nothing to show: explain why.
            Label {
                visible: !page.reader.ofonoPresent || page.reader.modems.length === 0
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeMedium
                text: page.reader.status !== "" ? page.reader.status
                                                : "Looking for a SIM…"
            }

            Repeater {
                model: page.reader.modems

                // One modem.
                Column {
                    id: modemItem
                    width: column.width
                    spacing: 0

                    property var modem: modelData

                    SectionHeader {
                        text: {
                            var name = modemItem.modem.model || modemItem.modem.path
                            return page.reader.modems.length > 1
                                   ? "Modem " + (index + 1) + " — " + name : name
                        }
                    }

                    Repeater {
                        model: modemItem.modem.groups

                        Column {
                            width: modemItem.width

                            property var group: modelData

                            Label {
                                x: Theme.horizontalPageMargin
                                topPadding: Theme.paddingMedium
                                bottomPadding: Theme.paddingSmall
                                color: Theme.highlightColor
                                font.pixelSize: Theme.fontSizeExtraSmall
                                font.bold: true
                                text: group.title.toUpperCase()
                            }

                            Repeater {
                                model: group.rows

                                BackgroundItem {
                                    id: rowItem
                                    width: modemItem.width
                                    height: Math.max(Theme.itemSizeExtraSmall, rowCol.height + Theme.paddingSmall)

                                    property var r: modelData

                                    onClicked: page.copy(r.value)

                                    Column {
                                        id: rowCol
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Theme.horizontalPageMargin
                                        width: parent.width - 2 * Theme.horizontalPageMargin

                                        Label {
                                            width: parent.width
                                            color: rowItem.highlighted ? Theme.secondaryHighlightColor
                                                                        : Theme.secondaryColor
                                            font.pixelSize: Theme.fontSizeExtraSmall
                                            text: r.label
                                        }
                                        Label {
                                            width: parent.width
                                            wrapMode: Text.WrapAnywhere
                                            color: rowItem.highlighted ? Theme.highlightColor
                                                                       : Theme.primaryColor
                                            font.pixelSize: Theme.fontSizeSmall
                                            font.family: r.mono ? "monospace" : Theme.fontFamily
                                            text: page.shown(r.label, r.value)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item { width: 1; height: Theme.paddingMedium }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.reader.modems.length > 0
                wrapMode: Text.Wrap
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
                text: "Tap a value to copy it. Read-only — nothing on the card is changed."
            }
        }
    }
}
