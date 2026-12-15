#ifndef SIMDECODE_H
#define SIMDECODE_H

#include <QString>
#include <QVariantMap>

// Pulls apart the identifiers a SIM reports, with no network or D-Bus of its
// own, so it can be unit-tested on its own. Everything here is public,
// standardised numbering (3GPP TS 23.003, ITU-T E.118): no secret key
// material is involved or derivable.
namespace SimDecode {

// The IMSI (up to 15 digits): MCC (3) + MNC (2 or 3) + MSIN. The MNC length
// isn't carried by the IMSI itself (it's in EF_AD on the card), so when it
// isn't given both splits are offered. Pass mncLen 2 or 3 if you know it
// (e.g. from ofono's MobileNetworkCode), 0 if not.
QVariantMap imsi(const QString &digits, int mncLen = 0);

// The ICCID (up to 20 digits, E.118): "89" telecom major industry id, a
// country code, the issuer and account, then a Luhn check digit.
QVariantMap iccid(const QString &digits);

// The country (or test allocation) for a mobile country code, or "" if the
// code isn't one this table knows.
QString country(const QString &mcc);

// The Luhn check digit for a payload of digits, and whether a full number
// (payload + its last digit) checks out.
int luhnCheckDigit(const QString &payload);
bool luhnValid(const QString &number);

}

#endif // SIMDECODE_H
