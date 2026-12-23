#include "module_adapter.h"

#include "logos_sdk.h"

namespace {

// The module answers { status, error, ... }, with the payload either beside
// those two or under `key`.
ModuleAdapter::Reply unwrap(const QVariantMap& reply, const QString& key = {})
{
    const QString status = reply.value(QStringLiteral("status")).toString();
    if (status != QLatin1String("ok")) {
        const QString error = reply.value(QStringLiteral("error")).toString();
        return { error.isEmpty() ? QStringLiteral("no_reply") : error, reply };
    }
    return { {}, key.isEmpty() ? reply : reply.value(key).toMap() };
}

QVariantMap ownerRequest(const QString& ownerId)
{
    return { { QStringLiteral("ownerId"), ownerId } };
}

} // namespace

ModuleAdapter::Reply ModuleAdapter::programInfo()
{
    return unwrap(m_modules.stablecoin_module.programInfo());
}

ModuleAdapter::Reply ModuleAdapter::protocolParameters()
{
    return unwrap(m_modules.stablecoin_module.protocolParameters(), QStringLiteral("protocolParameters"));
}

ModuleAdapter::Reply ModuleAdapter::currentGlobalState()
{
    return unwrap(m_modules.stablecoin_module.currentGlobalState(), QStringLiteral("currentGlobalState"));
}

ModuleAdapter::Reply ModuleAdapter::redemptionPriceState()
{
    return unwrap(m_modules.stablecoin_module.redemptionPriceState(), QStringLiteral("redemptionPriceState"));
}

ModuleAdapter::Reply ModuleAdapter::redemptionRateUpdateQuote()
{
    return unwrap(m_modules.stablecoin_module.redemptionRateUpdateQuote());
}

ModuleAdapter::Reply ModuleAdapter::positionHealth(const QString& ownerId)
{
    return unwrap(m_modules.stablecoin_module.positionHealth(ownerRequest(ownerId)));
}

ModuleAdapter::Reply ModuleAdapter::positionAccount(const QString& ownerId)
{
    return unwrap(m_modules.stablecoin_module.positionAccount(ownerRequest(ownerId)), QStringLiteral("position"));
}

QString ModuleAdapter::sequencerAddress()
{
    return m_modules.lez_core.get_sequencer_addr();
}

// lez_core has no "is a wallet open" call. This is the test the wallet code shared
// by the lez-programs apps uses: an open wallet has a sequencer or lists accounts.
bool ModuleAdapter::walletOpen()
{
    return !sequencerAddress().isEmpty() || !walletAccounts().isEmpty();
}

QVariantList ModuleAdapter::walletAccounts()
{
    return m_modules.lez_core.list_accounts();
}

QString ModuleAdapter::base58(const QString& accountIdHex)
{
    return m_modules.lez_core.account_id_to_base58(accountIdHex);
}
