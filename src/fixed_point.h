#pragma once

#include <optional>

#include <QString>

#include <boost/multiprecision/cpp_int.hpp>

// Exact integer maths for the program's amounts and rates. Nothing here, or
// anywhere else in this module, turns an amount or a rate into a double.
namespace fixed_point {

using Int = boost::multiprecision::cpp_int;

enum class Round { Down, Up };

// Rates, ratios and prices are integers scaled by 10^27.
inline constexpr int RATE_DECIMALS = 27;

// The chain does not store token decimals. 18 is what the reference deployment uses.
inline constexpr int TOKEN_DECIMALS = 18;

Int powerOfTen(int exponent);

// Digits only; no sign, space or exponent.
std::optional<Int> parse(const QString& digits);

QString toString(const Int& value);

Int divide(const Int& numerator, const Int& denominator, Round round);

// `value` / 10^decimals with at most `shown` decimals: "1,234.5". Trailing zeros go
// beyond `least` decimals. A non-zero value that rounds down to zero reads "< 0.000001".
QString decimal(const Int& value, int decimals, int shown, Round round, int least = 0);

// A 10^27 ratio as a percentage with at most two decimals, rounded down: "149.99%".
QString percent(const Int& ratio);

// What `rate` multiplies a value by when it applies once per millisecond for that long.
// `rate` and the result are integers scaled by `one`, and every step rounds the given way.
// Empty when the result is a millionfold or more.
std::optional<Int> compound(const Int& rate, quint64 milliseconds, const Int& one, Round round);

} // namespace fixed_point
