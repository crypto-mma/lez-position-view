import QtQuick

import Logos.Controls

// Takes the page's place while the protocol state is loading or can't be read.
LogosStateView {
    id: root

    property var protocol: ({})
    signal retry()

    readonly property string where: protocol.sequencer
        ? qsTr("Sequencer: %1").arg(protocol.sequencer) : ""

    // The info icon is black, and tinting alone leaves black as it is.
    iconItem.brightness: 1

    kind: protocol.state === "loading" ? LogosStateView.Loading
        : protocol.state === "read_failed" ? LogosStateView.Error : LogosStateView.Empty

    title: {
        switch (protocol.state) {
        case "loading": return qsTr("Reading the chain");
        case "no_program": return qsTr("No stablecoin program configured");
        case "bad_program": return qsTr("The configured program can't be used");
        case "wallet_closed": return qsTr("Your wallet isn't open");
        case "not_initialized": return qsTr("No stablecoin protocol at this address");
        default: return qsTr("Couldn't read the chain");
        }
    }

    message: {
        switch (protocol.state) {
        case "loading": return "";
        case "no_program":
            return qsTr("Set STABLECOIN_PROGRAM_ID to the program's address, then start Basecamp again.");
        case "bad_program":
            return qsTr("Check STABLECOIN_PROGRAM_ID and STABLECOIN_PROGRAM_BIN, then start Basecamp again. (%1)")
                .arg(protocol.code);
        case "wallet_closed":
            return qsTr("Chain reads go through the LEZ wallet. Open it in the wallet app, then try again. This app doesn't ask for your password.");
        case "not_initialized":
            return qsTr("Program %1 has no initialized protocol on this network. Check the program address and the network.").arg(protocol.programId ?? "")
                + (where ? "\n" + where : "");
        default:
            return qsTr("The wallet is open, but the read failed (%1). Nothing is shown because nothing could be checked.").arg(protocol.code ?? "")
                + (where ? "\n" + where : "");
        }
    }

    rightActions: [
        LogosButton {
            objectName: "retryButton"
            visible: ["wallet_closed", "not_initialized", "read_failed"].includes(root.protocol.state)
            text: qsTr("Try again")
            variant: LogosButton.Variant.Primary
            onClicked: root.retry()
        }
    ]
}
