import QtQml

// Calls to the backend. Only the latest turn's replies are delivered, so the answer to a
// superseded read never lands on the screen.
QtObject {
    id: root

    property int turn: 0

    function call(pending, turn, deliver) {
        logos.watch(pending, reply => {
            if (turn === root.turn)
                deliver(reply);
        }, error => {
            if (turn === root.turn)
                deliver({ state: "read_failed", code: String(error) });
        });
    }
}
