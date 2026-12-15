import QtQuick 2.0
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: page.width
            spacing: Theme.paddingMedium

            PageHeader { title: "About SIM Reader" }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                text: "Version " + appVersion + " · by Valatalo"
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
                text: "Reads the SIM(s) in the phone through ofono and decodes "
                      + "the identifiers (IMSI, ICCID) — handy for checking a "
                      + "test SIM programmed for a core-network lab."
            }

            SectionHeader { text: "What it reads" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: "IMSI, ICCID, home PLMN (MCC/MNC), service provider, "
                      + "phone number, PIN state and retries, service numbers, "
                      + "and the serving network. The IMSI and ICCID are broken "
                      + "down (country, operator code, subscriber part, Luhn "
                      + "check) from public numbering standards."
            }

            SectionHeader { text: "What it can't do" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: "It's read-only, and it never sees the Ki — that key never "
                      + "leaves the card, by design. Changing the IMSI, Ki, OPc "
                      + "or MSISDN needs the card's ADM key and is done on a PC "
                      + "with a USB reader and pySim, on a programmable test SIM. "
                      + "This app is for reading and verifying what's on the card."
            }

            SectionHeader { text: "Made with AI-assisted tools" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                text: "This app has been created using AI generated code (Claude code)."
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "More from me"
                onClicked: Qt.openUrlExternally("https://openrepos.net/user/19764/programs")
            }

            Item { width: 1; height: Theme.paddingMedium }
        }
    }
}
