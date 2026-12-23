#pragma once

#include <QString>
#include <QVariantMap>

// Turns module replies into what the screen shows. Pure functions, no module calls.
//
// Every amount, rate and ratio in a result is a map { text, raw }: `text` is for
// reading, `raw` is the integer the module reported (or an exact integer derived
// from it). Every time is a map { utc, raw, behindMs }, where behindMs is how far
// the chain clock is behind this computer's.
//
// A reply that contradicts itself, or lacks a field, gives state "read_failed"
// with code "unexpected_reply", never a partly filled screen.
namespace screen_model {

QVariantMap failure(const QString& state, const QString& code = {});

// state "ok", redemptionPrice, redemptionRate, minimumRatio, yearlyFee, frozen,
// priceLimitMs (how old a market price may be), time, rateSetAt. redemptionRate and
// yearlyFee are our own estimates: `text` is the change over a year, `raw` is the module's
// rate per millisecond, and `direction` is 1 for growth, -1 for decline, else 0.
QVariantMap protocol(const QVariantMap& globals, const QVariantMap& parameters,
                     const QVariantMap& priceState, qint64 nowMs);

// The market price that steers the redemption price. state: "fresh" (with
// marketPrice), "stale" (with marketPrice, ageMs and limitMs), "future", "zero",
// "missing", "unknown" (the module cannot decode this feed), "read_failed" (with
// code). The module gives an age only when the price is stale.
QVariantMap priceFeed(const QString& error, const QVariantMap& quote);

// state "ok", safe, debtFree, tooLarge, collateral, debt, required, margin,
// minimumRatio, redemptionPrice, ownerId, vaultId, time. `margin` is the collateral
// above the minimum when safe, else what is missing. With debt there is also `ratio`.
// When safe there is also used { text, permille }, the share of the collateral needed.
QVariantMap position(const QVariantMap& health, qint64 nowMs);

// Our own estimate of the same position if both rates stay as they are and someone updates
// the protocol at least every 7 days, the most that the program counts for one update.
// horizons: { days, ratio } for 1, 7, 30 and 90 days. minimumAfterMs: when the collateral no
// longer exceeds what the debt needs; missing if that takes more than 90 days. Rounds
// against the owner. Empty without debt, or when the rates are too large to follow.
QVariantMap estimate(const QVariantMap& health, const QString& feePerMillisecond,
                     const QString& redemptionRatePerMillisecond);

} // namespace screen_model
