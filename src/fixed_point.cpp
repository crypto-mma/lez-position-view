#include "fixed_point.h"

#include <algorithm>

namespace fixed_point {

Int powerOfTen(int exponent)
{
    return boost::multiprecision::pow(Int(10), static_cast<unsigned>(exponent));
}

std::optional<Int> parse(const QString& digits)
{
    const bool valid = !digits.isEmpty()
        && std::all_of(digits.cbegin(), digits.cend(), [](QChar c) { return c >= u'0' && c <= u'9'; });
    if (!valid)
        return std::nullopt;

    Int value = 0;
    for (const QChar c : digits)
        value = value * 10 + (c.unicode() - u'0');
    return value;
}

QString toString(const Int& value)
{
    return QString::fromStdString(value.str());
}

Int divide(const Int& numerator, const Int& denominator, Round round)
{
    Int quotient, remainder;
    boost::multiprecision::divide_qr(numerator, denominator, quotient, remainder);
    if (round == Round::Up && remainder != 0)
        ++quotient;
    return quotient;
}

QString decimal(const Int& value, int decimals, int shown, Round round, int least)
{
    const Int step = powerOfTen(decimals - shown);
    const Int rounded = divide(value, step, round);
    if (rounded == 0 && value != 0)
        return QStringLiteral("< 0.") + QString(shown - 1, u'0') + u'1';

    QString digits = toString(rounded).rightJustified(shown + 1, u'0');
    QString fraction = digits.right(shown);
    QString whole = digits.chopped(shown);

    while (fraction.size() > least && fraction.endsWith(u'0'))
        fraction.chop(1);
    for (qsizetype i = whole.size() - 3; i > 0; i -= 3)
        whole.insert(i, u',');

    return fraction.isEmpty() ? whole : whole + u'.' + fraction;
}

QString percent(const Int& ratio)
{
    return decimal(ratio, RATE_DECIMALS - 2, 2, Round::Down) + u'%';
}

std::optional<Int> compound(const Int& rate, quint64 milliseconds, const Int& one, Round round)
{
    const Int limit = one * 1'000'000;

    Int growth = one;
    Int power = rate;
    for (quint64 left = milliseconds; left != 0; left >>= 1) {
        if (left & 1)
            growth = divide(growth * power, one, round);
        if (left > 1)
            power = divide(power * power, one, round);
        if (growth >= limit || power >= limit)
            return std::nullopt;
    }
    return growth;
}

} // namespace fixed_point
