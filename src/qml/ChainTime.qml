import QtQuick

import Logos.Theme
import Logos.Controls

// The moment a set of values refers to, a warning when that moment is old, and
// which sequencer answered.
LogosText {
    id: root

    property var time
    property string source: ""

    text: [
        Words.asOf(time),
        Words.late(time) ? qsTr("That is %1 behind this computer, so the chain may have stopped.")
            .arg(Words.duration(time.behindMs)) : "",
        source ? qsTr("Read from %1").arg(source) : ""
    ].filter(part => part !== "").join(" ")
    color: Words.late(time) ? Theme.palette.warning : Theme.palette.textSecondary
    wrapMode: Text.Wrap
}
