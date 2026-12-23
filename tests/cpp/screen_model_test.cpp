#include "fixed_point.h"
#include "screen_model.h"

#include <QTest>

using fixed_point::Int;
using fixed_point::Round;

namespace {

const QString TOKEN = QString(18, u'0');
const QString RAY = QString(27, u'0');

Int integer(const QString& digits)
{
    return *fixed_point::parse(digits);
}

// A positionHealth reply computed the way the program documents it.
QVariantMap health(const QString& collateral, const QString& normalizedDebt,
                   const QString& accumulator, const QString& ratio)
{
    const Int one = fixed_point::powerOfTen(27);
    const Int value = integer(collateral) * one * one * one;
    const Int required = integer(normalizedDebt) * integer(accumulator) * one * integer(ratio);
    return {
        { "ownerId", "owner" },
        { "vaultId", "vault" },
        { "collateralAmount", collateral },
        { "normalizedDebtAmount", normalizedDebt },
        { "nominalDebt", fixed_point::toString(integer(normalizedDebt) * integer(accumulator) / one) },
        { "currentRedemptionPrice", fixed_point::toString(one) },
        { "minimumCollateralizationRatio", ratio },
        { "collateralValue", fixed_point::toString(value) },
        { "requiredCollateralValue", fixed_point::toString(required) },
        { "requirementSaturated", false },
        { "isCollateralized", value >= required },
        { "projectedAt", "1798035815963" },
    };
}

QString text(const QVariantMap& map, const char* name)
{
    return map.value(name).toMap().value("text").toString();
}

QString raw(const QVariantMap& map, const char* name)
{
    return map.value(name).toMap().value("raw").toString();
}

QVariantMap quoteWith(const QVariantMap& blocker)
{
    return { { "errors", QVariantList { blocker } }, { "marketPrice", "1" + RAY } };
}

} // namespace

class ScreenModelTest : public QObject
{
    Q_OBJECT

private slots:
    void parsesDigitsOnly()
    {
        for (const char* bad : { "", " 1", "-1", "1e3", "0x1", "1.0" })
            QVERIFY(!fixed_point::parse(QString::fromLatin1(bad)));
        const QString large = QString(155, u'9');
        QCOMPARE(fixed_point::toString(integer(large)), large);
    }

    void formatsDecimals_data()
    {
        QTest::addColumn<QString>("digits");
        QTest::addColumn<bool>("up");
        QTest::addColumn<QString>("expected");
        QTest::newRow("zero") << "0" << false << "0";
        QTest::newRow("whole") << "600" + TOKEN << false << "600";
        QTest::newRow("grouped") << "1234567" + TOKEN << false << "1,234,567";
        QTest::newRow("down") << "1999999999999999999" << false << "1.999999";
        QTest::newRow("up") << "1999999999999999999" << true << "2";
        QTest::newRow("dust down") << "1" << false << "< 0.000001";
        QTest::newRow("dust up") << "1" << true << "0.000001";
        QTest::newRow("beyond a double") << "9007199254740993" + TOKEN << false << "9,007,199,254,740,993";
    }

    void formatsDecimals()
    {
        QFETCH(QString, digits);
        QFETCH(bool, up);
        QFETCH(QString, expected);
        QCOMPARE(fixed_point::decimal(integer(digits), 18, 6, up ? Round::Up : Round::Down), expected);
    }

    void yearlyFee()
    {
        const auto yearly = [](const QString& rate) { return fixed_point::yearlyGrowth(integer(rate)); };
        QCOMPARE(fixed_point::percent(*yearly("1" + RAY)), "0%");
        // e^(1.5e-12 * 31,536,000,000) - 1 = 4.8442%
        QCOMPARE(fixed_point::percent(*yearly("1000000000001500000000000000")), "4.84%");
        QVERIFY(!yearly("1000001000000000000000000000"));
    }

    void safePosition()
    {
        const auto p = screen_model::position(
            health("600" + TOKEN, "200" + TOKEN, "1" + RAY, "15" + QString(26, u'0')), 1798035825963);
        QCOMPARE(p.value("state"), "ok");
        QCOMPARE(p.value("safe"), true);
        QCOMPARE(text(p, "required"), "300");
        QCOMPARE(text(p, "margin"), "300");
        QCOMPARE(text(p, "ratio"), "300%");
        QCOMPARE(p.value("used").toMap().value("permille"), 500);
        QCOMPARE(p.value("time").toMap().value("utc"), "2026-12-23 14:23:35 UTC");
        QCOMPARE(p.value("time").toMap().value("behindMs").toLongLong(), 10000);
    }

    void shortfallIsWhatIsMissing()
    {
        const auto p = screen_model::position(
            health("320" + TOKEN, "200" + TOKEN, "1" + RAY, "2" + RAY), 0);
        QCOMPARE(p.value("safe"), false);
        QCOMPARE(text(p, "margin"), "80");
        QCOMPARE(text(p, "ratio"), "160%");
        QVERIFY(!p.contains("used"));
    }

    // One unit of accumulator past equality: unsafe, never shown as "150%" or "0 short".
    void oneUnitPastTheMinimum()
    {
        const auto p = screen_model::position(
            health("300" + TOKEN, "200" + TOKEN, "1000000000000000000000000001", "15" + QString(26, u'0')), 0);
        QCOMPARE(p.value("safe"), false);
        QCOMPARE(raw(p, "margin"), "1");
        QCOMPARE(text(p, "margin"), "0.000001");
        QCOMPARE(text(p, "ratio"), "149.99%");
    }

    void exactlyAtTheMinimum()
    {
        const auto p = screen_model::position(
            health("300" + TOKEN, "200" + TOKEN, "1" + RAY, "15" + QString(26, u'0')), 0);
        QCOMPARE(p.value("safe"), true);
        QCOMPARE(raw(p, "margin"), "0");
        QCOMPARE(text(p, "ratio"), "150%");

        // Equal amounts read the same, although collateral rounds down and the requirement up.
        const QString uneven = "400000036002401620191";
        const auto q = screen_model::position(health(uneven, uneven, "1" + RAY, "1" + RAY), 0);
        QCOMPARE(raw(q, "margin"), "0");
        QCOMPARE(text(q, "collateral"), "400.000036");
        QCOMPARE(text(q, "required"), "400.000036");
    }

    // A position above the minimum never shows a requirement larger than its collateral.
    void justAboveTheMinimum()
    {
        const auto p = screen_model::position(
            health("400000036002401620192", "400000036002401620191", "1" + RAY, "1" + RAY), 0);
        QCOMPARE(p.value("safe"), true);
        QCOMPARE(raw(p, "margin"), "1");
        QCOMPARE(text(p, "collateral"), "400.000036");
        QCOMPARE(text(p, "required"), "400.000036");
        QCOMPARE(raw(p, "required"), "400000036002401620191");

        // With room for it, the requirement still rounds up.
        const auto q = screen_model::position(
            health("400000037000000000000", "400000036002401620191", "1" + RAY, "1" + RAY), 0);
        QCOMPARE(text(q, "collateral"), "400.000037");
        QCOMPARE(text(q, "required"), "400.000037");
    }

    void noDebt()
    {
        const auto p = screen_model::position(health("5" + TOKEN, "0", "1" + RAY, "2" + RAY), 0);
        QCOMPARE(p.value("debtFree"), true);
        QCOMPARE(p.value("safe"), true);
        QVERIFY(!p.contains("ratio"));
    }

    void saturatedRequirement()
    {
        QVariantMap reply = health("5" + TOKEN, "1" + TOKEN, "1" + RAY, "2" + RAY);
        reply["requirementSaturated"] = true;
        reply["isCollateralized"] = false;
        reply["requiredCollateralValue"] = "1" + QString(150, u'0');
        const auto p = screen_model::position(reply, 0);
        QCOMPARE(p.value("tooLarge"), true);
        QCOMPARE(p.value("safe"), false);
        QVERIFY(!p.contains("ratio"));
    }

    void refusesIncompleteOrContradictoryReplies()
    {
        const QVariantMap good = health("600" + TOKEN, "200" + TOKEN, "1" + RAY, "2" + RAY);
        for (const QString& name : { "collateralAmount", "nominalDebt", "requiredCollateralValue",
                                     "isCollateralized", "projectedAt" }) {
            QVariantMap reply = good;
            reply.remove(name);
            QCOMPARE(screen_model::position(reply, 0).value("code"), "unexpected_reply");
        }
        QVariantMap flipped = good;
        flipped["isCollateralized"] = false;
        QCOMPARE(screen_model::position(flipped, 0).value("code"), "unexpected_reply");
        QVariantMap rescaled = good;
        rescaled["collateralValue"] = "600";
        QCOMPARE(screen_model::position(rescaled, 0).value("code"), "unexpected_reply");
    }

    void priceFeedStates()
    {
        const auto state = [](const QVariantMap& quote) {
            return screen_model::priceFeed({}, quote).value("state").toString();
        };
        const auto stale = screen_model::priceFeed({}, quoteWith({ { "code", "oracle_stale" },
            { "details", QVariantMap { { "oracleAgeMilliseconds", "86400001" },
                                       { "maximumOraclePriceAgeMilliseconds", "86400000" } } } }));
        QCOMPARE(stale.value("state"), "stale");
        QCOMPARE(stale.value("ageMs").toLongLong(), 86400001);
        QCOMPARE(state(quoteWith({ { "code", "oracle_unavailable" } })), "missing");
        QCOMPARE(state(quoteWith({ { "code", "oracle_future" } })), "future");
        QCOMPARE(state(quoteWith({ { "code", "oracle_price_zero" } })), "zero");
        // Too soon to update the rate says nothing against the price.
        QCOMPARE(state(quoteWith({ { "code", "rate_update_too_soon" } })), "fresh");
        QCOMPARE(state({ { "marketPrice", QVariant() } }), "unknown");
        QCOMPARE(screen_model::priceFeed("account_read_failed", {}).value("state"), "read_failed");
    }

    void protocolNeedsEveryField()
    {
        const QVariantMap globals { { "currentRedemptionPrice", "1" + RAY },
                                    { "projectedAt", "1798035815963" }, { "lastUpdatedAt", "1" } };
        QVariantMap parameters { { "minimumCollateralizationRatio", "15" + QString(26, u'0') },
                                 { "stabilityFeePerMillisecond", "1000000000001500000000000000" },
                                 { "isFrozen", true } };
        const auto p = screen_model::protocol(globals, parameters, 0);
        QCOMPARE(text(p, "redemptionPrice"), "1.00");
        QCOMPARE(text(p, "minimumRatio"), "150%");
        QCOMPARE(text(p, "yearlyFee"), "4.84%");
        QCOMPARE(p.value("frozen"), true);
        parameters.remove("isFrozen");
        QCOMPARE(screen_model::protocol(globals, parameters, 0).value("state"), "read_failed");
    }
};

QTEST_GUILESS_MAIN(ScreenModelTest)
#include "screen_model_test.moc"
