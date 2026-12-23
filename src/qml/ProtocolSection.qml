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
    readonly property var feed: protocol.priceFeed ?? ({})
    // Shown when the backend gives no figure for a year.
    readonly property string tooFast: loaded ? qsTr("Over 100,000,000%") : ""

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
            objectName: "redemptionRateCard"
            label: qsTr("Redemption rate")
            value: root.protocol.redemptionRate?.text || root.tooFast
            caption: {
                switch (root.protocol.redemptionRate?.direction) {
                case 1: return qsTr("Rise per year, estimated");
                case -1: return qsTr("Fall per year, estimated");
                default: return qsTr("The price isn't moving");
                }
            }
            valueFontSizeMode: Text.HorizontalFit
        }
        LogosStatCard {
            objectName: "marketPriceCard"
            label: qsTr("Market price")
            value: root.feed.marketPrice?.text ?? qsTr("Unknown")
            severity: root.feed.state === "stale" ? LogosStatCard.Warning : LogosStatCard.None
            // The module gives the age only once the price is too old.
            caption: root.feed.state === "stale" ? qsTr("%1 old").arg(Words.duration(root.feed.ageMs))
                : root.feed.state === "fresh" ? qsTr("At most %1 old").arg(Words.duration(root.protocol.priceLimitMs))
                : qsTr("See the notice above")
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
            value: root.protocol.yearlyFee?.text || root.tooFast
            caption: qsTr("Per year, estimated")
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

    LogosText {
        objectName: "yearlyNote"
        Layout.fillWidth: true
        text: qsTr("The app works out the two yearly figures itself. stablecoin_module 0.3.0 gives both rates per millisecond only, and the app compounds them over 365 days.")
        color: Theme.palette.textSecondary
        wrapMode: Text.Wrap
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
        note: qsTr("Prices, ratios and rates are integers scaled by 10^27.")
        rows: !root.loaded ? [] : [
            { label: qsTr("Redemption price"), value: root.protocol.redemptionPrice.raw },
            { label: qsTr("Redemption rate per millisecond"), value: root.protocol.redemptionRate.raw },
            { label: qsTr("Market price"), value: root.feed.marketPrice?.raw ?? qsTr("Unknown") },
            { label: qsTr("Minimum ratio"), value: root.protocol.minimumRatio.raw },
            { label: qsTr("Fee per millisecond"), value: root.protocol.yearlyFee.raw },
            { label: qsTr("Chain time, milliseconds"), value: root.protocol.time.raw },
            { label: qsTr("Program"), value: root.protocol.programId }
        ]
    }
}
