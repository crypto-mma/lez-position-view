import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Layouts

// One position: whose it is, a verdict in words, the figures behind it, and the exact integers.
LogosFrame {
    id: root

    property var position: ({ state: "idle" })
    property string owner: ""
    signal retry()

    readonly property bool loaded: position.state === "ok"
    readonly property color verdictColor: position.safe ? Theme.palette.success : Theme.palette.error

    backgroundColor: Theme.palette.backgroundInset
    borderColor: Theme.palette.borderSubtle
    radius: Theme.spacing.radiusLarge
    padding: Theme.spacing.xlarge

    function headline() {
        if (position.tooLarge)
            return qsTr("The required collateral is too large to calculate.");
        if (position.debtFree)
            return qsTr("This position has no debt.");
        if (position.margin.raw === "0")
            return qsTr("This position is exactly at the minimum.");
        return position.safe ? qsTr("This position is above the minimum.")
                             : qsTr("This position is below the minimum.");
    }

    function explanation() {
        if (position.tooLarge)
            return qsTr("The protocol treats it as below the minimum.");
        if (position.debtFree)
            return qsTr("None of its %1 collateral is needed to back debt.").arg(position.collateral.text);
        const held = qsTr("It holds %1 collateral and its debt needs %2.")
            .arg(position.collateral.text).arg(position.required.text);
        if (!position.safe)
            return held + " " + qsTr("It is short by %1. Until more collateral is added or debt is repaid, the program refuses new borrowing and withdrawals.")
                .arg(position.margin.text);
        if (position.margin.raw === "0")
            return held + " " + qsTr("There is nothing to spare.");
        return held + " " + qsTr("That leaves %1 to spare.").arg(position.margin.text);
    }

    contentItem: ColumnLayout {
        spacing: Theme.spacing.large

        LogosStateView {
            objectName: "positionState"
            Layout.fillWidth: true
            Layout.topMargin: Theme.spacing.large
            Layout.bottomMargin: Theme.spacing.large
            visible: !root.loaded
            // The info icon is black, and tinting alone leaves black as it is.
            iconItem.brightness: 1

            kind: root.position.state === "loading" ? LogosStateView.Loading
                : ["idle", "not_read", "invalid_owner", "not_found"].includes(root.position.state)
                    ? LogosStateView.Empty : LogosStateView.Error
            title: {
                switch (root.position.state) {
                case "idle": return qsTr("Enter an owner address");
                case "not_read": return qsTr("This address hasn't been read yet");
                case "invalid_owner": return qsTr("No position to show");
                case "loading": return qsTr("Reading the position");
                case "not_found": return qsTr("Position not found");
                case "wallet_closed": return qsTr("Your wallet isn't open");
                default: return qsTr("Couldn't read this position");
                }
            }
            message: {
                switch (root.position.state) {
                case "idle": return qsTr("Its collateral, debt and margin over the minimum appear here.");
                case "not_read": return qsTr("Press Show position to read it.");
                case "not_found": return qsTr("This program has no open position for %1.").arg(root.owner);
                case "wallet_closed": return qsTr("Open it in the wallet app, then try again.");
                case "invalid_owner":
                case "loading": return "";
                default: return qsTr("The read failed (%1), so no position is shown.").arg(root.position.code ?? "");
                }
            }
            rightActions: [
                LogosButton {
                    visible: ["wallet_closed", "read_failed"].includes(root.position.state)
                    text: qsTr("Try again")
                    onClicked: root.retry()
                }
            ]
        }

        ColumnLayout {
            visible: root.loaded
            Layout.fillWidth: true
            spacing: Theme.spacing.medium

            // From the account that was read, not from the field.
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacing.small

                LogosText {
                    text: qsTr("Owner")
                    color: Theme.palette.textSecondary
                }
                LogosCopyableText {
                    objectName: "positionOwner"
                    Layout.fillWidth: true
                    text: root.position.ownerId ?? ""
                }
            }
            LogosText {
                objectName: "verdictHeadline"
                Layout.fillWidth: true
                text: root.loaded ? root.headline() : ""
                font.pixelSize: Theme.typography.panelTitleText
                font.weight: Theme.typography.weightBold
                color: root.verdictColor
                wrapMode: Text.Wrap
            }
            LogosText {
                objectName: "verdictExplanation"
                Layout.fillWidth: true
                text: root.loaded ? root.explanation() : ""
                font.pixelSize: Theme.typography.subtitleText
                color: Theme.palette.textSecondary
                wrapMode: Text.Wrap
            }

            // Only while there is something to spare: past the minimum the bar is
            // always full and says nothing the words above don't.
            ColumnLayout {
                objectName: "usedBar"
                visible: root.position.safe === true && !root.position.debtFree
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacing.small
                spacing: Theme.spacing.small

                LogosProgressBar {
                    Layout.fillWidth: true
                    to: 1000
                    value: root.position.used?.permille ?? 0
                    fillColor: root.verdictColor
                    Accessible.name: usedText.text
                }
                LogosText {
                    id: usedText
                    text: qsTr("%1 of the collateral is needed to stay at the minimum.").arg(root.position.used?.text ?? "")
                    font.pixelSize: Theme.typography.secondaryText
                    color: Theme.palette.textSecondary
                }
            }

            LogosCardGrid {
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacing.small

                LogosStatCard {
                    objectName: "collateralCard"
                    label: qsTr("Collateral")
                    value: root.position.collateral?.text ?? ""
                    valueFontSizeMode: Text.HorizontalFit
                }
                LogosStatCard {
                    objectName: "debtCard"
                    label: qsTr("Projected debt")
                    value: root.position.debt?.text ?? ""
                    caption: qsTr("Includes the stability fee")
                    valueFontSizeMode: Text.HorizontalFit
                }
                LogosStatCard {
                    objectName: "requiredCard"
                    label: qsTr("Required collateral")
                    value: root.position.tooLarge ? qsTr("Too large") : root.position.required?.text ?? ""
                    caption: root.loaded ? qsTr("At the %1 minimum").arg(root.position.minimumRatio.text) : ""
                    valueFontSizeMode: Text.HorizontalFit
                }
                LogosStatCard {
                    objectName: "ratioCard"
                    label: qsTr("Collateral ratio")
                    value: root.position.debtFree ? qsTr("No debt") : root.position.ratio?.text ?? qsTr("Unknown")
                    valueColor: root.position.ratio ? root.verdictColor : Theme.palette.text
                    caption: root.loaded ? qsTr("Minimum %1").arg(root.position.minimumRatio.text) : ""
                    valueFontSizeMode: Text.HorizontalFit
                }
            }

            EstimateSection {
                objectName: "estimateSection"
                visible: !!root.position.estimate?.horizons
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacing.small
                Layout.bottomMargin: Theme.spacing.small
                position: root.position
            }

            LogosText {
                objectName: "feeLimit"
                Layout.fillWidth: true
                text: qsTr("The program adds the fee and moves the redemption price for at most 7 days after its last update. The figures shown do the same.")
                color: Theme.palette.textSecondary
                wrapMode: Text.Wrap
            }
            ChainTime {
                objectName: "positionTime"
                Layout.fillWidth: true
                time: root.position.time
            }

            ExactValues {
                objectName: "positionExact"
                Layout.fillWidth: true
                note: qsTr("Amounts above assume tokens with 18 decimals and are shortened to 6. The chain doesn't record decimals.")
                rows: !root.loaded ? [] : [
                    { label: qsTr("Collateral, base units"), value: root.position.collateral.raw },
                    { label: qsTr("Projected debt, base units"), value: root.position.debt.raw },
                    { label: qsTr("Required collateral, base units"), value: root.position.required.raw },
                    { label: qsTr("Chain time, milliseconds"), value: root.position.time.raw },
                    { label: qsTr("Collateral vault"), value: root.position.vaultId }
                ]
            }
        }
    }
}
