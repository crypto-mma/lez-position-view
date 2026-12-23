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

// state "ok", redemptionPrice, minimumRatio, yearlyFee, frozen, time, rateSetAt
QVariantMap protocol(const QVariantMap& globals, const QVariantMap& parameters, qint64 nowMs);

// The market price that steers the redemption price. state: "fresh", "stale"
// (with ageMs and limitMs), "future", "zero", "missing", "unknown" (the module
// cannot decode this feed), "read_failed" (with code).
QVariantMap priceFeed(const QString& error, const QVariantMap& quote);

// state "ok", safe, debtFree, tooLarge, collateral, debt, required, margin,
// minimumRatio, redemptionPrice, ownerId, vaultId, time. `margin` is the collateral
// above the minimum when safe, else what is missing. With debt there is also `ratio`.
// When safe there is also used { text, permille }, the share of the collateral needed.
QVariantMap position(const QVariantMap& health, qint64 nowMs);

} // namespace screen_model
