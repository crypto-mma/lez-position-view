#pragma once

#include <QString>
#include <QVariantList>
#include <QVariantMap>

struct LogosModules;

// Every call this app makes to another module is in module_adapter.cpp, and all
// of them read. If stablecoin_module or lez_core changes, this is the file to edit.
class ModuleAdapter
{
public:
    // `error` is empty on success, otherwise the module's error code. "no_reply"
    // is ours: the module did not answer.
    struct Reply {
        QString error;
        QVariantMap value;
    };

    explicit ModuleAdapter(LogosModules& modules) : m_modules(modules) {}

    // stablecoin_module
    Reply programInfo();
    Reply protocolParameters();
    Reply currentGlobalState();
    Reply redemptionPriceState();
    Reply redemptionRateUpdateQuote();
    Reply positionHealth(const QString& ownerId);
    Reply positionAccount(const QString& ownerId);

    // lez_core
    QString sequencerAddress();
    bool walletOpen();
    // { account_id, is_public } for each account of the open wallet. Empty when
    // there is none, and also when lez_core can't tell.
    QVariantList walletAccounts();
    QString base58(const QString& accountIdHex);

private:
    LogosModules& m_modules;
};
