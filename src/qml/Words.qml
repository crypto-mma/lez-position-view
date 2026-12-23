pragma Singleton
import QtQml

// Durations and chain times in words. These are milliseconds, not amounts or rates.
QtObject {
    // A chain clock further behind than this is called out.
    readonly property int lateAfterMs: 10 * 60 * 1000

    function duration(ms) {
        const seconds = Math.floor(Number(ms) / 1000);
        if (seconds < 120)
            return qsTr("%1 s").arg(Math.max(0, seconds));
        if (seconds < 120 * 60)
            return qsTr("%1 minutes").arg(Math.floor(seconds / 60));
        if (seconds < 48 * 3600)
            return qsTr("%1 hours").arg(Math.floor(seconds / 3600));
        return qsTr("%1 days").arg(Math.floor(seconds / 86400));
    }

    function asOf(time) {
        return time ? qsTr("As of %1, by the chain's clock.").arg(time.utc) : "";
    }

    function late(time) {
        return !!time && time.behindMs > lateAfterMs;
    }
}
