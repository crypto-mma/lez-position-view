import QtQuick

import Logos.Controls

// Says so when the market price feed can't be relied on. The feed steers the
// redemption price, so a stopped feed means the price follows an old rate, then stands still.
LogosNotice {
    id: root

    property var feed: ({})
    property var rateSetAt: ({})

    shown: !!feed.state && feed.state !== "fresh"
    severity: feed.state === "unknown" ? LogosNotice.Info : LogosNotice.Warning

    title: {
        switch (feed.state) {
        case "stale": return qsTr("Stale market price");
        case "missing": return qsTr("No market price");
        case "future": return qsTr("Market price dated in the future");
        case "zero": return qsTr("Market price is zero");
        case "unknown": return qsTr("Market price not checked");
        default: return qsTr("Couldn't read the market price");
        }
    }

    message: {
        const effect = qsTr("The redemption price below follows the rate set on %1, for at most 7 days after that.").arg(rateSetAt.utc ?? "");
        switch (feed.state) {
        case "stale":
            return qsTr("The last market price is %1 old. The protocol accepts prices up to %2 old.")
                .arg(Words.duration(feed.ageMs)).arg(Words.duration(feed.limitMs)) + " " + effect;
        case "unknown":
            return qsTr("Its age can't be shown because TWAP_ORACLE_PROGRAM_ID isn't set or the feed uses another format.");
        case "read_failed":
            return qsTr("The read failed (%1).").arg(feed.code) + " " + effect;
        default:
            return effect;
        }
    }
}
