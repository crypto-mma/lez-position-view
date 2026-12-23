import QtQuick

// The position app can't open a wallet, so tests/position.mjs has this do it, as a wallet app
// would. It never displays the recovery phrase it gets back; the wallet is deleted with the test.
Rectangle {
    objectName: "walletOpener"

    property string outcome: ""
    property int added: 0

    function create(directory) {
        logos.callModuleAsync("lez_core", "create_new",
            [directory + "/wallet_config.json", directory + "/storage.json", "test", true],
            reply => outcome = reply.includes("error") ? reply : "created", 30000);
    }

    function addAccounts(count) {
        added = 0;
        for (let i = 0; i < count; ++i)
            logos.callModuleAsync("lez_core", "create_account_public", [], () => ++added, 30000);
    }
}
