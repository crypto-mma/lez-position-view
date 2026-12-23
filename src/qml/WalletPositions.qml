import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// The positions of the open wallet. stablecoin_module 0.3.0 has no call that lists them, so this
// asks about the wallet's public accounts one at a time. Nothing is read until someone presses
// the button, because the node can tell from the questions which accounts belong together.
ColumnLayout {
    id: root

    property var backend
    property bool ready: false
    property var protocol: ({})
    // The owner whose position is on screen.
    property string owner: ""
    signal chosen(string owner)

    // walletAccounts' reply, and what came of asking about its owners in turn.
    property var accounts: ({ state: "idle" })
    property int asked: 0
    property var found: []
    property var failed: []

    readonly property int total: accounts.owners?.length ?? 0
    readonly property bool listing: accounts.state === "loading" || asked < total

    spacing: Theme.spacing.medium

    Reads { id: reads }

    function forget() {
        ++reads.turn;
        accounts = { state: "idle" };
        asked = 0;
        found = [];
        failed = [];
    }

    function list() {
        forget();
        accounts = { state: "loading" };
        const turn = reads.turn;
        const fee = protocol.yearlyFee.raw;
        const rate = protocol.redemptionRate.raw;
        reads.call(backend.walletAccounts(), turn, reply => {
            accounts = reply;
            askNext(turn, fee, rate);
        });
    }

    function askNext(turn, fee, rate) {
        if (asked >= total)
            return;
        const next = accounts.owners[asked];
        reads.call(backend.readPosition(next, fee, rate), turn, reply => {
            if (reply.state === "ok")
                found = found.concat([reply]);
            else if (reply.state !== "not_found")
                failed = failed.concat([next]);
            ++asked;
            askNext(turn, fee, rate);
        });
    }

    function summary() {
        switch (accounts.state) {
        case "idle": return "";
        case "loading": return qsTr("Asking the wallet for its accounts.");
        case "wallet_closed": return qsTr("Your wallet isn't open. Open it in the wallet app, then try again.");
        case "ok": break;
        default: return qsTr("Couldn't list the wallet's accounts (%1).").arg(accounts.code ?? "");
        }
        if (listing)
            return qsTr("Reading account %1 of %2.").arg(asked + 1).arg(total);

        const parts = [];
        if (accounts.publicCount === 0)
            parts.push(qsTr("The wallet lists no public accounts. It answers the same when it can't read them."));
        else if (found.length > 0)
            parts.push(qsTr("Positions found: %1. Public accounts read: %2.")
                .arg(found.length).arg(total - failed.length));
        else if (failed.length === 0)
            parts.push(qsTr("No positions. Public accounts read: %1.").arg(total));
        if (failed.length > 0)
            parts.push(qsTr("Reads that failed: %1. Those accounts may have a position.").arg(failed.length));
        if (accounts.publicCount > total)
            parts.push(qsTr("The wallet has %1 public accounts, and only the first %2 are read.")
                .arg(accounts.publicCount).arg(total));
        if (accounts.privateCount > 0)
            parts.push(qsTr("Private accounts left out: %1. This app doesn't support them.").arg(accounts.privateCount));
        return parts.join(" ");
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spacing.large

        LogosButton {
            objectName: "listButton"
            text: qsTr("Find my positions")
            enabled: root.ready && !root.listing
            onClicked: if (enabled) root.list()
        }
        LogosText {
            objectName: "listPrivacy"
            Layout.fillWidth: true
            text: qsTr("This asks the node about each public account in your wallet, so the node can tell that they belong together.")
            color: Theme.palette.textSecondary
            wrapMode: Text.Wrap
        }
    }

    LogosText {
        objectName: "listSummary"
        Layout.fillWidth: true
        visible: text !== ""
        text: root.summary()
        color: root.failed.length > 0 ? Theme.palette.warning : Theme.palette.text
        wrapMode: Text.Wrap
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: root.found.length + root.failed.length > 0
        spacing: 0

        Repeater {
            model: root.found

            LogosListRow {
                required property var modelData
                objectName: "listedPosition"
                Layout.fillWidth: true
                title: modelData.ownerId
                subtitle: Words.standing(modelData)
                value: modelData.ratio?.text ?? ""
                selected: modelData.ownerId === root.owner
                showChevron: true
                onClicked: root.chosen(modelData.ownerId)
            }
        }
        Repeater {
            model: root.failed

            LogosListRow {
                required property var modelData
                objectName: "unreadAccount"
                Layout.fillWidth: true
                title: modelData
                subtitle: qsTr("Couldn't be read. It may have a position.")
                selected: modelData === root.owner
                showChevron: true
                onClicked: root.chosen(modelData)
            }
        }
    }

    LogosText {
        objectName: "listNote"
        Layout.fillWidth: true
        visible: root.accounts.state === "ok"
        text: [
            Words.asOf(root.found[0]?.time),
            qsTr("The app goes through your accounts itself, because stablecoin_module 0.3.0 has no call that lists positions.")
        ].filter(part => part !== "").join(" ")
        font.pixelSize: Theme.typography.secondaryText
        color: Theme.palette.textSecondary
        wrapMode: Text.Wrap
    }
}
