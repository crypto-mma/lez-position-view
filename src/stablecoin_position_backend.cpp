#include "stablecoin_position_backend.h"

#include "screen_model.h"

#include <QDateTime>

namespace {

bool sameAmounts(const QVariantMap& health, const QVariantMap& account)
{
    for (const auto* key : { "collateralAmount", "normalizedDebtAmount" }) {
        const QString name = QString::fromLatin1(key);
        if (health.value(name) != account.value(name))
            return false;
    }
    return true;
}

} // namespace

QVariantMap StablecoinPositionBackend::readProtocol()
{
    ModuleAdapter adapter(modules());

    const auto program = adapter.programInfo();
    if (!program.error.isEmpty())
        return describeFailure(adapter, program.error);

    const auto source = [&](QVariantMap result) {
        result.insert(QStringLiteral("programId"), program.value.value(QStringLiteral("programId")));
        result.insert(QStringLiteral("sequencer"), adapter.sequencerAddress());
        return result;
    };

    const auto globals = adapter.currentGlobalState();
    if (!globals.error.isEmpty())
        return source(describeFailure(adapter, globals.error));
    const auto parameters = adapter.protocolParameters();
    if (!parameters.error.isEmpty())
        return source(describeFailure(adapter, parameters.error));

    QVariantMap result = screen_model::protocol(
        globals.value, parameters.value, QDateTime::currentMSecsSinceEpoch());
    const auto quote = adapter.redemptionRateUpdateQuote();
    result.insert(QStringLiteral("priceFeed"), screen_model::priceFeed(quote.error, quote.value));
    return source(result);
}

QVariantMap StablecoinPositionBackend::readPosition(QString ownerId)
{
    ModuleAdapter adapter(modules());
    const QString owner = ownerId.trimmed();

    // Two reads, two moments. If a transaction lands between them, read again.
    for (int attempt = 0; attempt < 3; ++attempt) {
        const auto health = adapter.positionHealth(owner);
        if (!health.error.isEmpty())
            return describeFailure(adapter, health.error);
        const auto account = adapter.positionAccount(owner);
        if (!account.error.isEmpty())
            return describeFailure(adapter, account.error);
        if (sameAmounts(health.value, account.value))
            return screen_model::position(health.value, QDateTime::currentMSecsSinceEpoch());
    }
    return screen_model::failure(QStringLiteral("read_failed"), QStringLiteral("changed_while_reading"));
}

QVariantMap StablecoinPositionBackend::describeFailure(ModuleAdapter& adapter, const QString& error)
{
    if (error == QLatin1String("config_missing"))
        return screen_model::failure(QStringLiteral("no_program"), error);
    if (error == QLatin1String("invalid_program_id") || error == QLatin1String("invalid_program_binary")
        || error == QLatin1String("program_binary_mismatch")
        || error == QLatin1String("program_header_unavailable"))
        return screen_model::failure(QStringLiteral("bad_program"), error);
    if (error == QLatin1String("not_initialized"))
        return screen_model::failure(QStringLiteral("not_initialized"), error);
    if (error == QLatin1String("invalid_account_id"))
        return screen_model::failure(QStringLiteral("invalid_owner"), error);
    if (error == QLatin1String("not_found") || error == QLatin1String("position_not_found"))
        return screen_model::failure(QStringLiteral("not_found"), error);
    // stablecoin_module reports a closed wallet and a failed read alike.
    if (error == QLatin1String("account_read_failed") && !adapter.walletOpen())
        return screen_model::failure(QStringLiteral("wallet_closed"), error);
    return screen_model::failure(QStringLiteral("read_failed"), error);
}
