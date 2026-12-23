import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls

// What the position comes to if nothing changes. This is our own estimate, and the screen says
// so: stablecoin_module 0.3.0 has no call that projects a position.
ColumnLayout {
    id: root

    property var position: ({})
    property int chosen: 2

    readonly property var estimate: position.estimate ?? ({})
    readonly property var horizon: estimate.horizons?.[chosen]

    spacing: Theme.spacing.medium

    function outcome() {
        const after = estimate.minimumAfterMs;
        const ratio = qsTr("After %1 its ratio would be %2. The minimum is %3.")
            .arg(root.period(horizon.days)).arg(horizon.ratio.text).arg(position.minimumRatio.text);
        if (after === 0)
            return ratio + " " + qsTr("It is at or below the minimum now.");
        if (after === undefined || after > horizon.days * 86400000)
            return ratio + " " + qsTr("It wouldn't reach the minimum in that time.");
        return ratio + " " + qsTr("It would reach the minimum after %1.").arg(Words.duration(after));
    }

    function period(days) {
        return days === 1 ? qsTr("1 day") : qsTr("%1 days").arg(days);
    }

    LogosText {
        text: qsTr("Estimate if nothing changes")
        font.weight: Theme.typography.weightBold
    }
    LogosSegmentedControl {
        objectName: "horizonChoice"
        Layout.fillWidth: true
        model: (root.estimate.horizons ?? []).map(horizon => root.period(horizon.days))
        currentIndex: root.chosen
        onActivated: index => root.chosen = index
        Accessible.name: qsTr("How far ahead to estimate")
    }
    LogosText {
        objectName: "estimateOutcome"
        Layout.fillWidth: true
        text: root.horizon ? root.outcome() : ""
        wrapMode: Text.Wrap
    }
    LogosText {
        objectName: "estimateAssumptions"
        Layout.fillWidth: true
        text: qsTr("The app works out this estimate itself, because stablecoin_module 0.3.0 has no call for it. It assumes that the redemption rate and the stability fee stay as they are now, and that someone updates the protocol at least every 7 days. The rate will change, so expect another result. Without an update the program counts only 7 days, and then its own figures stand still.")
        font.pixelSize: Theme.typography.secondaryText
        color: Theme.palette.textSecondary
        wrapMode: Text.Wrap
    }
}
