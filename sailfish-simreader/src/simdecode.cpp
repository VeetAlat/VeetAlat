#include "simdecode.h"

#include <QHash>
#include <QSet>

namespace {

bool allDigits(const QString &s)
{
    if (s.isEmpty())
        return false;
    for (const QChar &c : s)
        if (c < QLatin1Char('0') || c > QLatin1Char('9'))
            return false;
    return true;
}

// Mobile country codes (ITU-T E.212). Not every allocation, but all of
// Europe and North America, the larger networks elsewhere, and the test
// ranges a core-network lab actually uses. Unknown codes fall through to "".
const QHash<QString, QString> &mccTable()
{
    static const QHash<QString, QString> t = {
        {"001", "Test network"},
        {"202", "Greece"}, {"204", "Netherlands"}, {"206", "Belgium"},
        {"208", "France"}, {"212", "Monaco"}, {"213", "Andorra"},
        {"214", "Spain"}, {"216", "Hungary"}, {"218", "Bosnia and Herzegovina"},
        {"219", "Croatia"}, {"220", "Serbia"}, {"221", "Kosovo"},
        {"222", "Italy"}, {"226", "Romania"}, {"228", "Switzerland"},
        {"230", "Czechia"}, {"231", "Slovakia"}, {"232", "Austria"},
        {"234", "United Kingdom"}, {"235", "United Kingdom"},
        {"238", "Denmark"}, {"240", "Sweden"}, {"242", "Norway"},
        {"244", "Finland"}, {"246", "Lithuania"}, {"247", "Latvia"},
        {"248", "Estonia"}, {"250", "Russia"}, {"255", "Ukraine"},
        {"257", "Belarus"}, {"259", "Moldova"}, {"260", "Poland"},
        {"262", "Germany"}, {"266", "Gibraltar"}, {"268", "Portugal"},
        {"270", "Luxembourg"}, {"272", "Ireland"}, {"274", "Iceland"},
        {"276", "Albania"}, {"278", "Malta"}, {"280", "Cyprus"},
        {"282", "Georgia"}, {"283", "Armenia"}, {"284", "Bulgaria"},
        {"286", "Turkey"}, {"288", "Faroe Islands"}, {"290", "Greenland"},
        {"292", "San Marino"}, {"293", "Slovenia"}, {"294", "North Macedonia"},
        {"295", "Liechtenstein"}, {"297", "Montenegro"},
        {"302", "Canada"}, {"308", "Saint Pierre and Miquelon"},
        {"310", "United States"}, {"311", "United States"},
        {"312", "United States"}, {"313", "United States"},
        {"314", "United States"}, {"315", "United States"},
        {"316", "United States"}, {"330", "Puerto Rico"},
        {"334", "Mexico"}, {"338", "Jamaica"}, {"340", "French Caribbean"},
        {"342", "Barbados"}, {"346", "Cayman Islands"}, {"350", "Bermuda"},
        {"352", "Grenada"}, {"354", "British Virgin Islands"},
        {"356", "Saint Kitts and Nevis"}, {"358", "Saint Lucia"},
        {"360", "Saint Vincent and the Grenadines"}, {"362", "Curaçao"},
        {"363", "Aruba"}, {"364", "Bahamas"}, {"365", "Anguilla"},
        {"366", "Dominica"}, {"368", "Cuba"}, {"370", "Dominican Republic"},
        {"372", "Haiti"}, {"374", "Trinidad and Tobago"},
        {"400", "Azerbaijan"}, {"401", "Kazakhstan"}, {"402", "Bhutan"},
        {"404", "India"}, {"405", "India"}, {"406", "India"},
        {"410", "Pakistan"}, {"412", "Afghanistan"}, {"413", "Sri Lanka"},
        {"414", "Myanmar"}, {"415", "Lebanon"}, {"416", "Jordan"},
        {"417", "Syria"}, {"418", "Iraq"}, {"419", "Kuwait"},
        {"420", "Saudi Arabia"}, {"421", "Yemen"}, {"422", "Oman"},
        {"424", "United Arab Emirates"}, {"425", "Israel"}, {"426", "Bahrain"},
        {"427", "Qatar"}, {"428", "Mongolia"}, {"429", "Nepal"},
        {"432", "Iran"}, {"434", "Uzbekistan"}, {"436", "Tajikistan"},
        {"437", "Kyrgyzstan"}, {"438", "Turkmenistan"}, {"440", "Japan"},
        {"441", "Japan"}, {"450", "South Korea"}, {"452", "Vietnam"},
        {"454", "Hong Kong"}, {"455", "Macau"}, {"456", "Cambodia"},
        {"457", "Laos"}, {"460", "China"}, {"466", "Taiwan"},
        {"467", "North Korea"}, {"470", "Bangladesh"}, {"472", "Maldives"},
        {"502", "Malaysia"}, {"505", "Australia"}, {"510", "Indonesia"},
        {"515", "Philippines"}, {"520", "Thailand"}, {"525", "Singapore"},
        {"528", "Brunei"}, {"530", "New Zealand"}, {"536", "Nauru"},
        {"537", "Papua New Guinea"}, {"539", "Tonga"}, {"540", "Solomon Islands"},
        {"541", "Vanuatu"}, {"542", "Fiji"}, {"545", "Kiribati"},
        {"546", "New Caledonia"}, {"547", "French Polynesia"}, {"548", "Cook Islands"},
        {"602", "Egypt"}, {"603", "Algeria"}, {"604", "Morocco"},
        {"605", "Tunisia"}, {"606", "Libya"}, {"607", "Gambia"},
        {"608", "Senegal"}, {"609", "Mauritania"}, {"610", "Mali"},
        {"611", "Guinea"}, {"612", "Ivory Coast"}, {"613", "Burkina Faso"},
        {"614", "Niger"}, {"615", "Togo"}, {"616", "Benin"},
        {"617", "Mauritius"}, {"618", "Liberia"}, {"619", "Sierra Leone"},
        {"620", "Ghana"}, {"621", "Nigeria"}, {"622", "Chad"},
        {"623", "Central African Republic"}, {"624", "Cameroon"},
        {"625", "Cape Verde"}, {"626", "São Tomé and Príncipe"},
        {"627", "Equatorial Guinea"}, {"628", "Gabon"}, {"629", "Congo"},
        {"630", "DR Congo"}, {"631", "Angola"}, {"632", "Guinea-Bissau"},
        {"633", "Seychelles"}, {"634", "Sudan"}, {"635", "Rwanda"},
        {"636", "Ethiopia"}, {"637", "Somalia"}, {"638", "Djibouti"},
        {"639", "Kenya"}, {"640", "Tanzania"}, {"641", "Uganda"},
        {"642", "Burundi"}, {"643", "Mozambique"}, {"645", "Zambia"},
        {"646", "Madagascar"}, {"647", "Réunion"}, {"648", "Zimbabwe"},
        {"649", "Namibia"}, {"650", "Malawi"}, {"651", "Lesotho"},
        {"652", "Botswana"}, {"653", "Eswatini"}, {"654", "Comoros"},
        {"655", "South Africa"}, {"657", "Eritrea"}, {"658", "Saint Helena"},
        {"659", "South Sudan"},
        {"702", "Belize"}, {"704", "Guatemala"}, {"706", "El Salvador"},
        {"708", "Honduras"}, {"710", "Nicaragua"}, {"712", "Costa Rica"},
        {"714", "Panama"}, {"716", "Peru"}, {"722", "Argentina"},
        {"724", "Brazil"}, {"730", "Chile"}, {"732", "Colombia"},
        {"734", "Venezuela"}, {"736", "Bolivia"}, {"738", "Guyana"},
        {"740", "Ecuador"}, {"742", "French Guiana"}, {"744", "Paraguay"},
        {"746", "Suriname"}, {"748", "Uruguay"}, {"750", "Falkland Islands"},
        {"901", "International (shared/satellite)"},
        {"902", "International (test)"},
        {"991", "International (trial)"},
        {"999", "Internal/test use"},
    };
    return t;
}

// MCCs where the MNC is three digits (chiefly the North American Numbering
// Plan). Elsewhere two digits is the common case; EF_AD is authoritative.
bool mncIsThreeDigits(const QString &mcc)
{
    static const QSet<QString> three = {
        "310", "311", "312", "313", "314", "315", "316", // United States
        "302",                                            // Canada
        "334",                                            // Mexico
        "338", "342", "344", "346", "348", "365", "374",  // various Caribbean
        "732",                                            // Colombia
    };
    return three.contains(mcc);
}

} // namespace

namespace SimDecode {

QString country(const QString &mcc)
{
    return mccTable().value(mcc, QString());
}

int luhnCheckDigit(const QString &payload)
{
    // The check digit makes the whole number pass the Luhn test: double every
    // second digit counting left from the (future) check position.
    int sum = 0;
    bool dbl = true;
    for (int i = payload.size() - 1; i >= 0; --i) {
        int d = payload.at(i).digitValue();
        if (d < 0)
            return -1;
        if (dbl) {
            d *= 2;
            if (d > 9)
                d -= 9;
        }
        sum += d;
        dbl = !dbl;
    }
    return (10 - (sum % 10)) % 10;
}

bool luhnValid(const QString &number)
{
    if (number.size() < 2 || !allDigits(number))
        return false;
    const QString payload = number.left(number.size() - 1);
    const int check = number.at(number.size() - 1).digitValue();
    return luhnCheckDigit(payload) == check;
}

QVariantMap imsi(const QString &raw, int mncLen)
{
    const QString d = raw.trimmed();
    QVariantMap m;
    m.insert(QStringLiteral("digits"), d);
    m.insert(QStringLiteral("length"), d.size());

    // A real IMSI is 6 to 15 digits; it must at least carry MCC + MNC + some
    // MSIN to be worth splitting.
    const bool wellFormed = allDigits(d) && d.size() >= 6 && d.size() <= 15;
    m.insert(QStringLiteral("valid"), wellFormed);
    if (!wellFormed) {
        m.insert(QStringLiteral("note"),
                 d.isEmpty() ? QStringLiteral("not reported")
                             : QStringLiteral("not a 6–15 digit IMSI"));
        return m;
    }

    const QString mcc = d.left(3);
    m.insert(QStringLiteral("mcc"), mcc);
    const QString ctry = country(mcc);
    m.insert(QStringLiteral("country"), ctry);

    // Both possible MNC splits, so the MSIN is right whichever the card uses.
    const QString mnc2 = d.mid(3, 2), msin2 = d.mid(5);
    const QString mnc3 = d.mid(3, 3), msin3 = d.mid(6);
    m.insert(QStringLiteral("mnc2"), mnc2);
    m.insert(QStringLiteral("mnc3"), mnc3);

    int chosen = mncLen;
    if (chosen != 2 && chosen != 3)
        chosen = mncIsThreeDigits(mcc) ? 3 : 2;
    const bool known = (mncLen == 2 || mncLen == 3) || mncIsThreeDigits(mcc);
    m.insert(QStringLiteral("mncLen"), chosen);
    m.insert(QStringLiteral("mnc"), chosen == 3 ? mnc3 : mnc2);
    m.insert(QStringLiteral("msin"), chosen == 3 ? msin3 : msin2);
    m.insert(QStringLiteral("mncLenKnown"), known);
    if (!known)
        m.insert(QStringLiteral("note"),
                 QStringLiteral("MNC length not known here; EF_AD or the "
                                "network's MNC decides (2 shown, 3 also given)"));
    return m;
}

QVariantMap iccid(const QString &raw)
{
    QString d = raw.trimmed();
    // ICCIDs are sometimes padded to 20 nibbles with a trailing 'F'.
    if (d.endsWith(QLatin1Char('F')) || d.endsWith(QLatin1Char('f')))
        d.chop(1);

    QVariantMap m;
    m.insert(QStringLiteral("digits"), d);
    m.insert(QStringLiteral("length"), d.size());

    const bool wellFormed = allDigits(d) && d.size() >= 18 && d.size() <= 20;
    m.insert(QStringLiteral("valid"), wellFormed);
    if (!wellFormed) {
        m.insert(QStringLiteral("note"),
                 d.isEmpty() ? QStringLiteral("not reported")
                             : QStringLiteral("not an 18–20 digit ICCID"));
        return m;
    }

    const QString mii = d.left(2);
    m.insert(QStringLiteral("mii"), mii);
    m.insert(QStringLiteral("isTelecom"), mii == QStringLiteral("89"));

    // After "89" the country code is 1–3 digits (E.164); 3 is the safe,
    // common assumption for display.
    const QString cc = d.mid(2, 3);
    m.insert(QStringLiteral("countryCode"), cc);

    const bool luhn = luhnValid(d);
    m.insert(QStringLiteral("luhnOk"), luhn);
    m.insert(QStringLiteral("checkDigit"), d.right(1));
    m.insert(QStringLiteral("expectedCheckDigit"),
             luhnCheckDigit(d.left(d.size() - 1)));
    if (!(mii == QStringLiteral("89")))
        m.insert(QStringLiteral("note"),
                 QStringLiteral("does not start with 89 (telecom)"));
    else if (!luhn)
        m.insert(QStringLiteral("note"),
                 QStringLiteral("Luhn check digit does not match"));
    return m;
}

} // namespace SimDecode
