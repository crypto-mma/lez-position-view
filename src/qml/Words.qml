pragma Singleton
import QtQml

// Durations and chain times in words, which are milliseconds and not amounts or rates, and a
// position's state in a few words.
QtObject {
    // A chain clock further than this from the computer's is called out.
    readonly property int clockToleranceMs: 10 * 60 * 1000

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

    function standing(position) {
        if (position.tooLarge)
            return qsTr("Required collateral too large to calculate");
        if (position.debtFree)
            return qsTr("No debt");
        if (position.margin.raw === "0")
            return qsTr("Exactly at the minimum");
        return position.safe ? qsTr("Above the minimum") : qsTr("Below the minimum");
    }

    function asOf(time) {
        return time ? qsTr("As of %1, by the chain's clock.").arg(time.utc) : "";
    }

    function clockWarning(time) {
        if (!time || Math.abs(time.behindMs) <= clockToleranceMs)
            return "";
        return time.behindMs > 0
            ? qsTr("That is %1 behind this computer, so the chain may have stopped.").arg(duration(time.behindMs))
            : qsTr("That is %1 ahead of this computer, so one of the two clocks is wrong.").arg(duration(-time.behindMs));
    }
}
