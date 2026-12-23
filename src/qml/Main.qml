import QtQuick
import QtQuick.Layouts

import Logos.Theme
import Logos.Controls
import Logos.Layouts

// One screen: the position of one owner, and the protocol state it depends on.
// The backend does all the maths; this file chooses words and layout. A failed
// read replaces what was shown, so no old figure is left looking current.
Rectangle {
    id: root
    objectName: "stablecoinPosition"

    readonly property string moduleName: "stablecoin_position"
    readonly property var backend: logos.module(moduleName)
    property bool ready: false

    property var protocol: ({ state: "loading" })
    property var position: ({ state: "idle" })
    // The owner that `position` was read for, as typed.
    property string owner: ""

    // A position is on screen only while the field holds the address it was read for.
    // Otherwise one owner's figures would sit under another owner's address.
    readonly property string typedOwner: ownerField.text.trim()
    readonly property var shownPosition: typedOwner === owner ? position
        : ({ state: typedOwner === "" ? "idle" : "not_read" })

    readonly property bool reading: protocol.state === "loading" || position.state === "loading"

    color: Theme.palette.background

    QtObject {
        id: d

        // Replies to a superseded read are dropped.
        property int turn: 0

        function call(pending, turn, deliver) {
            logos.watch(pending, reply => {
                if (turn === d.turn)
                    deliver(reply);
            }, error => {
                if (turn === d.turn)
                    deliver({ state: "read_failed", code: String(error) });
            });
        }
    }

    // Reads the protocol first: without it a position has nothing to be measured against.
    function refresh() {
        if (!ready)
            return;
        const turn = ++d.turn;
        const reader = owner;
        protocol = { state: "loading" };
        position = { state: reader === "" ? "idle" : "loading" };
        d.call(backend.readProtocol(), turn, reply => {
            protocol = reply;
            if (reader === "")
                return;
            if (reply.state !== "ok") {
                position = { state: "idle" };
                return;
            }
            d.call(backend.readPosition(reader), turn, reply => position = reply);
        });
    }

    function show(ownerId) {
        // First, or the last owner's figures would count as this one's until the read starts.
        position = { state: "loading" };
        owner = ownerId;
        refresh();
    }

    Connections {
        target: logos
        function onViewModuleReadyChanged(name, isReady) {
            if (name !== root.moduleName)
                return;
            root.ready = isReady && root.backend !== null;
            root.refresh();
        }
    }
    Component.onCompleted: {
        root.ready = root.backend !== null && logos.isViewModuleReady(root.moduleName);
        root.refresh();
    }

    LogosScrollView {
        id: scroll
        anchors.fill: parent
        anchors.margins: Theme.pageMargin(root.width)
        contentWidth: availableWidth

        ColumnLayout {
            width: Math.min(scroll.availableWidth, Theme.layouts.cardGrid.maximumWidth)
            x: Math.max(0, (scroll.availableWidth - width) / 2)
            spacing: Theme.spacing.xlarge

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacing.large

                LogosPageHeader {
                    Layout.fillWidth: true
                    title: qsTr("Stablecoin position")
                    subtitle: qsTr("Read-only. This app never signs or sends anything.")
                }
                LogosButton {
                    objectName: "refreshButton"
                    Layout.alignment: Qt.AlignTop
                    visible: root.protocol.state === "ok"
                    enabled: root.ready && !root.reading
                    text: qsTr("Refresh")
                    onClicked: root.refresh()
                }
            }

            ProtocolProblem {
                objectName: "protocolProblem"
                Layout.fillWidth: true
                Layout.topMargin: Theme.spacing.xxlarge
                visible: root.protocol.state !== "ok"
                protocol: root.protocol
                onRetry: root.refresh()
            }

            ColumnLayout {
                visible: root.protocol.state === "ok"
                Layout.fillWidth: true
                spacing: Theme.spacing.xlarge

                LogosFormField {
                    Layout.fillWidth: true
                    label: qsTr("Owner address")
                    help: qsTr("The account that opened the position, in base58 or hex.")
                    error: root.shownPosition.state === "invalid_owner"
                        ? qsTr("That isn't a valid account address. Check for missing or extra characters.") : ""

                    RowLayout {
                        spacing: Theme.spacing.medium

                        LogosTextField {
                            id: ownerField
                            objectName: "ownerField"
                            Layout.fillWidth: true
                            placeholderText: qsTr("Paste an address")
                            Keys.onReturnPressed: showButton.clicked()
                            Keys.onEnterPressed: showButton.clicked()
                        }
                        LogosButton {
                            id: showButton
                            objectName: "showButton"
                            text: qsTr("Show position")
                            variant: LogosButton.Variant.Primary
                            enabled: root.ready && !root.reading && root.typedOwner !== ""
                            onClicked: if (enabled) root.show(root.typedOwner)
                        }
                    }
                }

                PriceNotice {
                    objectName: "priceNotice"
                    Layout.fillWidth: true
                    feed: root.protocol.priceFeed ?? ({})
                    rateSetAt: root.protocol.rateSetAt ?? ({})
                }

                PositionSection {
                    objectName: "positionSection"
                    Layout.fillWidth: true
                    position: root.shownPosition
                    owner: root.owner
                    onRetry: root.refresh()
                }

                ProtocolSection {
                    objectName: "protocolSection"
                    Layout.fillWidth: true
                    protocol: root.protocol
                }
            }
        }
    }
}
