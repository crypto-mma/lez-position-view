import QtQuick

import Logos.Theme
import Logos.Controls

// The moment a set of values refers to, a warning when that moment is far from
// this computer's clock, and which sequencer answered.
LogosText {
    id: root

    property var time
    property string source: ""
    readonly property string warning: Words.clockWarning(time)

    text: [
        Words.asOf(time),
        warning,
        source ? qsTr("Read from %1").arg(source) : ""
    ].filter(part => part !== "").join(" ")
    color: warning ? Theme.palette.warning : Theme.palette.textSecondary
    wrapMode: Text.Wrap
}
