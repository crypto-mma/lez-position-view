#include "screen_model.h"

#include "fixed_point.h"

#include <QDateTime>
#include <QTimeZone>
#include <QVariantList>

namespace screen_model {

namespace {

using fixed_point::Int;
using fixed_point::Round;
using fixed_point::RATE_DECIMALS;
using fixed_point::TOKEN_DECIMALS;

// Decimals shown for amounts and prices. The raw integer is always there too.
constexpr int SHOWN_DECIMALS = 6;

constexpr quint64 DAY_MS = 24 * 60 * 60 * 1000;

QString field(const char* name)
{
    return QString::fromLatin1(name);
}

// Reads the fields of one reply and remembers whether any was missing or malformed.
class Fields
{
public:
    explicit Fields(const QVariantMap& map) : m_map(map) {}

    Int number(const char* name)
    {
        const auto value = fixed_point::parse(m_map.value(field(name)).toString());
        m_complete = m_complete && value.has_value();
        return value.value_or(Int(0));
    }

    bool flag(const char* name)
    {
        const QVariant value = m_map.value(field(name));
        m_complete = m_complete && value.typeId() == QMetaType::Bool;
        return value.toBool();
    }

    bool complete() const { return m_complete; }

private:
    const QVariantMap& m_map;
    bool m_complete = true;
};

QVariantMap shown(const QString& text, const Int& raw)
{
    return { { field("text"), text }, { field("raw"), fixed_point::toString(raw) } };
}

QVariantMap amount(const Int& value, Round round)
{
    return shown(fixed_point::decimal(value, TOKEN_DECIMALS, SHOWN_DECIMALS, round), value);
}

QVariantMap price(const Int& value)
{
    return shown(fixed_point::decimal(value, RATE_DECIMALS, SHOWN_DECIMALS, Round::Down, 2), value);
}

QVariantMap ratio(const Int& value)
{
    return shown(fixed_point::percent(value), value);
}

// The change over 365 days, cut to two decimals. No text when it is a millionfold or more.
QVariantMap yearly(const Int& ratePerMillisecond)
{
    const Int one = fixed_point::powerOfTen(RATE_DECIMALS);
    const auto growth = fixed_point::compound(ratePerMillisecond, 365 * DAY_MS, one, Round::Down);
    QVariantMap result = shown(growth ? fixed_point::percent(abs(*growth - one)) : QString(), ratePerMillisecond);
    result.insert(field("direction"), int(ratePerMillisecond > one) - int(ratePerMillisecond < one));
    return result;
}

QVariantMap time(const Int& milliseconds, qint64 nowMs)
{
    const auto at = milliseconds.convert_to<qint64>();
    return {
        { field("utc"), QDateTime::fromMSecsSinceEpoch(at, QTimeZone::UTC)
                            .toString(QStringLiteral("yyyy-MM-dd HH:mm:ss 'UTC'")) },
        { field("raw"), fixed_point::toString(milliseconds) },
        { field("behindMs"), nowMs - at },
    };
}

QVariantMap unexpected()
{
    return failure(QStringLiteral("read_failed"), QStringLiteral("unexpected_reply"));
}

} // namespace

QVariantMap failure(const QString& state, const QString& code)
{
    return { { field("state"), state }, { field("code"), code } };
}

QVariantMap protocol(const QVariantMap& globals, const QVariantMap& parameters,
                     const QVariantMap& priceState, qint64 nowMs)
{
    Fields state(globals);
    const Int redemptionPrice = state.number("currentRedemptionPrice");
    const Int projectedAt = state.number("projectedAt");
    const Int lastUpdatedAt = state.number("lastUpdatedAt");

    Fields settings(parameters);
    const Int minimumRatio = settings.number("minimumCollateralizationRatio");
    const Int feePerMillisecond = settings.number("stabilityFeePerMillisecond");
    const Int priceLimit = settings.number("maximumOraclePriceAgeMilliseconds");
    const bool frozen = settings.flag("isFrozen");

    Fields redemption(priceState);
    const Int ratePerMillisecond = redemption.number("redemptionRatePerMillisecond");

    if (!state.complete() || !settings.complete() || !redemption.complete())
        return unexpected();

    return {
        { field("state"), field("ok") },
        { field("redemptionPrice"), price(redemptionPrice) },
        { field("redemptionRate"), yearly(ratePerMillisecond) },
        { field("minimumRatio"), ratio(minimumRatio) },
        { field("yearlyFee"), yearly(feePerMillisecond) },
        { field("frozen"), frozen },
        { field("priceLimitMs"), priceLimit.convert_to<qint64>() },
        { field("time"), time(projectedAt, nowMs) },
        { field("rateSetAt"), time(lastUpdatedAt, nowMs) },
    };
}

QVariantMap priceFeed(const QString& error, const QVariantMap& quote)
{
    if (!error.isEmpty())
        return failure(QStringLiteral("read_failed"), error);

    const auto marketPrice = fixed_point::parse(quote.value(field("marketPrice")).toString());

    // "rate_update_too_soon" is about updating the rate, not about the price.
    for (const QVariant& entry : quote.value(field("errors")).toList()) {
        const QVariantMap blocker = entry.toMap();
        const QString code = blocker.value(field("code")).toString();
        if (code == QLatin1String("oracle_stale")) {
            const QVariantMap details = blocker.value(field("details")).toMap();
            QVariantMap feed = failure(QStringLiteral("stale"));
            feed.insert(field("ageMs"), details.value(field("oracleAgeMilliseconds")).toString().toLongLong());
            feed.insert(field("limitMs"),
                        details.value(field("maximumOraclePriceAgeMilliseconds")).toString().toLongLong());
            if (marketPrice)
                feed.insert(field("marketPrice"), price(*marketPrice));
            return feed;
        }
        if (code == QLatin1String("oracle_unavailable"))
            return failure(QStringLiteral("missing"));
        if (code == QLatin1String("oracle_future"))
            return failure(QStringLiteral("future"));
        if (code == QLatin1String("oracle_price_zero"))
            return failure(QStringLiteral("zero"));
    }

    if (quote.value(field("marketPrice")).toString().isEmpty())
        return failure(QStringLiteral("unknown"));
    if (!marketPrice)
        return unexpected();
    return { { field("state"), field("fresh") }, { field("marketPrice"), price(*marketPrice) } };
}

QVariantMap position(const QVariantMap& health, qint64 nowMs)
{
    Fields fields(health);
    const Int collateral = fields.number("collateralAmount");
    const Int normalizedDebt = fields.number("normalizedDebtAmount");
    const Int debt = fields.number("nominalDebt");
    const Int collateralValue = fields.number("collateralValue");
    const Int requiredValue = fields.number("requiredCollateralValue");
    const Int minimumRatio = fields.number("minimumCollateralizationRatio");
    const Int redemptionPrice = fields.number("currentRedemptionPrice");
    const Int projectedAt = fields.number("projectedAt");
    const bool tooLarge = fields.flag("requirementSaturated");
    const bool safe = fields.flag("isCollateralized");
    if (!fields.complete())
        return unexpected();

    // Both values are collateral base units scaled by three 10^27 factors: the
    // accumulated fee, the redemption price and the minimum ratio.
    const Int valueScale = fixed_point::powerOfTen(3 * RATE_DECIMALS);
    const Int required = fixed_point::divide(requiredValue, valueScale, Round::Up);
    if (collateralValue != collateral * valueScale || (!tooLarge && safe != (collateral >= required)))
        return unexpected();

    const Int margin = safe ? collateral - required : required - collateral;
    const Round against = safe ? Round::Down : Round::Up;
    // The requirement rounds up, unless that would show it above a collateral that covers it.
    const Int shownStep = fixed_point::powerOfTen(TOKEN_DECIMALS - SHOWN_DECIMALS);
    const bool roundsPast = safe
        && fixed_point::divide(required, shownStep, Round::Up)
            > fixed_point::divide(collateral, shownStep, Round::Down);
    QVariantMap result {
        { field("state"), field("ok") },
        { field("safe"), safe },
        { field("debtFree"), normalizedDebt == 0 },
        { field("tooLarge"), tooLarge },
        { field("collateral"), amount(collateral, Round::Down) },
        { field("debt"), amount(debt, Round::Up) },
        { field("required"), amount(required, roundsPast ? Round::Down : Round::Up) },
        { field("margin"), amount(margin, against) },
        { field("minimumRatio"), ratio(minimumRatio) },
        { field("redemptionPrice"), price(redemptionPrice) },
        { field("ownerId"), health.value(field("ownerId")).toString() },
        { field("vaultId"), health.value(field("vaultId")).toString() },
        { field("time"), time(projectedAt, nowMs) },
    };
    if (requiredValue != 0 && !tooLarge) {
        const Int held = collateralValue * minimumRatio / requiredValue;
        result.insert(field("ratio"), ratio(held));
    }
    if (safe && collateral != 0) {
        const Int used = fixed_point::divide(required * 1000, collateral, Round::Up);
        result.insert(field("used"), QVariantMap {
            { field("text"), fixed_point::decimal(used, 1, 1, Round::Up) + u'%' },
            { field("permille"), used.convert_to<int>() },
        });
    }
    return result;
}

QVariantMap estimate(const QVariantMap& health, const QString& feePerMillisecond,
                     const QString& redemptionRatePerMillisecond)
{
    Fields fields(health);
    const Int collateralValue = fields.number("collateralValue");
    const Int requiredValue = fields.number("requiredCollateralValue");
    const Int minimumRatio = fields.number("minimumCollateralizationRatio");
    const auto fee = fixed_point::parse(feePerMillisecond);
    const auto rate = fixed_point::parse(redemptionRatePerMillisecond);
    // The debt grows with the fee and the redemption price moves with the rate. The required
    // collateral is a product of both, so each millisecond multiplies it by fee x rate.
    const Int perMillisecond = fee && rate ? Int(*fee * *rate) : Int(0);
    if (!fields.complete() || fields.flag("requirementSaturated") || requiredValue == 0 || perMillisecond == 0)
        return {};

    const Int one = fixed_point::powerOfTen(2 * RATE_DECIMALS);
    const auto growthAfter = [&](quint64 milliseconds) {
        return fixed_point::compound(perMillisecond, milliseconds, one, Round::Up);
    };
    const auto atMinimum = [&](quint64 milliseconds) {
        return requiredValue * *growthAfter(milliseconds) >= collateralValue * one;
    };

    quint64 last = 0;
    QVariantList horizons;
    for (const int days : { 1, 7, 30, 90 }) {
        last = days * DAY_MS;
        const auto growth = growthAfter(last);
        if (!growth)
            return {};
        const Int held = collateralValue * minimumRatio * one / (requiredValue * *growth);
        horizons.append(QVariantMap { { field("days"), days }, { field("ratio"), ratio(held) } });
    }
    QVariantMap result { { field("horizons"), horizons } };

    // The first millisecond at the minimum: now, or found by halving the longest horizon.
    if (atMinimum(0)) {
        result.insert(field("minimumAfterMs"), 0);
    } else if (atMinimum(last)) {
        quint64 before = 0;
        while (last - before > 1) {
            const quint64 middle = before + (last - before) / 2;
            (atMinimum(middle) ? last : before) = middle;
        }
        result.insert(field("minimumAfterMs"), last);
    }
    return result;
}

} // namespace screen_model
