import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Layouts

// The protocol state every position is measured against.
ColumnLayout {
    id: root

    property var protocol: ({})
    readonly property bool loaded: protocol.state === "ok"

    spacing: Theme.spacing.medium

    LogosText {
        text: qsTr("Protocol")
        font.pixelSize: Theme.typography.panelTitleText
        font.weight: Theme.typography.weightBold
    }

    LogosNotice {
        objectName: "frozenNotice"
        Layout.fillWidth: true
        severity: LogosNotice.Warning
        shown: root.protocol.frozen === true
        title: qsTr("The protocol is frozen")
        message: qsTr("Opening positions, borrowing, and withdrawing collateral that backs debt are paused. Deposits and repayments still work.")
    }

    LogosCardGrid {
        Layout.fillWidth: true

        LogosStatCard {
            objectName: "redemptionPriceCard"
            label: qsTr("Redemption price")
            value: root.protocol.redemptionPrice?.text ?? ""
            caption: qsTr("Collateral per stablecoin")
            valueFontSizeMode: Text.HorizontalFit
        }
        LogosStatCard {
            objectName: "minimumRatioCard"
            label: qsTr("Minimum ratio")
            value: root.protocol.minimumRatio?.text ?? ""
            caption: qsTr("Collateral to debt")
            valueFontSizeMode: Text.HorizontalFit
        }
        LogosStatCard {
            objectName: "feeCard"
            label: qsTr("Stability fee")
            value: root.protocol.yearlyFee?.text || (root.loaded ? qsTr("Over 100,000,000%") : "")
            caption: qsTr("Per year, added to debt")
            valueFontSizeMode: Text.HorizontalFit
        }
        LogosStatCard {
            objectName: "statusCard"
            label: qsTr("Status")
            value: !root.loaded ? "" : root.protocol.frozen ? qsTr("Frozen") : qsTr("Active")
            severity: root.protocol.frozen ? LogosStatCard.Warning : LogosStatCard.None
            caption: root.protocol.frozen ? qsTr("Borrowing is paused") : qsTr("Borrowing is allowed")
        }
    }

    ChainTime {
        objectName: "protocolTime"
        Layout.fillWidth: true
        time: root.protocol.time
        source: root.protocol.sequencer ?? ""
    }

    ExactValues {
        objectName: "protocolExact"
        Layout.fillWidth: true
        note: qsTr("Rates are integers scaled by 10^27. The yearly fee compounds the per-millisecond rate over 365 days.")
        rows: !root.loaded ? [] : [
            { label: qsTr("Redemption price"), value: root.protocol.redemptionPrice.raw },
            { label: qsTr("Minimum ratio"), value: root.protocol.minimumRatio.raw },
            { label: qsTr("Fee per millisecond"), value: root.protocol.yearlyFee.raw },
            { label: qsTr("Chain time, milliseconds"), value: root.protocol.time.raw },
            { label: qsTr("Program"), value: root.protocol.programId }
        ]
    }
}
