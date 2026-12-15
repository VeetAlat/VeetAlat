#include "simreader.h"
#include "simdecode.h"

#include <QDBusArgument>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusReply>
#include <QDBusServiceWatcher>
#include <QDBusSignature>
#include <QDBusVariant>

namespace {

const QString kService = QStringLiteral("org.ofono");
const QString kManager = QStringLiteral("org.ofono.Manager");
const QString kModem = QStringLiteral("org.ofono.Modem");
const QString kSim = QStringLiteral("org.ofono.SimManager");
const QString kNetReg = QStringLiteral("org.ofono.NetworkRegistration");

QVariant demarshal(const QDBusArgument &arg);

// D-Bus variants and nested containers arrive wrapped; unwrap to plain
// QVariant/QVariantList/QVariantMap.
QVariant unwrap(const QVariant &v)
{
    if (v.canConvert<QDBusVariant>())
        return unwrap(v.value<QDBusVariant>().variant());
    if (v.canConvert<QDBusArgument>())
        return demarshal(v.value<QDBusArgument>());
    return v;
}

QVariant demarshal(const QDBusArgument &arg)
{
    switch (arg.currentType()) {
    case QDBusArgument::BasicType: {
        const QString sig = arg.currentSignature();
        const char t = sig.isEmpty() ? '?' : sig.at(0).toLatin1();
        switch (t) {
        case 's': { QString x; arg >> x; return x; }
        case 'o': { QDBusObjectPath x; arg >> x; return x.path(); }
        case 'g': { QDBusSignature x; arg >> x; return x.signature(); }
        case 'b': { bool x; arg >> x; return x; }
        case 'y': { uchar x; arg >> x; return uint(x); }
        case 'n': { short x; arg >> x; return int(x); }
        case 'q': { ushort x; arg >> x; return uint(x); }
        case 'i': { int x; arg >> x; return x; }
        case 'u': { uint x; arg >> x; return x; }
        case 'x': { qlonglong x; arg >> x; return x; }
        case 't': { qulonglong x; arg >> x; return x; }
        case 'd': { double x; arg >> x; return x; }
        default: return QVariant();
        }
    }
    case QDBusArgument::VariantType: {
        QDBusVariant v;
        arg >> v;
        return unwrap(v.variant());
    }
    case QDBusArgument::ArrayType: {
        QVariantList list;
        arg.beginArray();
        while (!arg.atEnd())
            list << demarshal(arg);
        arg.endArray();
        return list;
    }
    case QDBusArgument::MapType: {
        QVariantMap map;
        arg.beginMap();
        while (!arg.atEnd()) {
            arg.beginMapEntry();
            QString key;
            arg >> key;
            const QVariant val = demarshal(arg);
            arg.endMapEntry();
            map.insert(key, val);
        }
        arg.endMap();
        return map;
    }
    case QDBusArgument::StructureType: {
        QVariantList list;
        arg.beginStructure();
        while (!arg.atEnd())
            list << demarshal(arg);
        arg.endStructure();
        return list;
    }
    default:
        return QVariant();
    }
}

QString str(const QVariantMap &m, const char *key)
{
    return m.value(QLatin1String(key)).toString();
}

// A display row. mono marks identifiers shown in a monospace font.
QVariantMap row(const QString &label, const QString &value, bool mono = false)
{
    QVariantMap r;
    r.insert(QStringLiteral("label"), label);
    r.insert(QStringLiteral("value"), value);
    r.insert(QStringLiteral("mono"), mono);
    return r;
}

QVariantMap group(const QString &title, const QVariantList &rows)
{
    QVariantMap g;
    g.insert(QStringLiteral("title"), title);
    g.insert(QStringLiteral("rows"), rows);
    return g;
}

QString yesNo(bool b) { return b ? QStringLiteral("yes") : QStringLiteral("no"); }

} // namespace

SimReader::SimReader(QObject *parent)
    : QObject(parent), m_bus(QDBusConnection::systemBus())
{
    m_coalesce.setSingleShot(true);
    m_coalesce.setInterval(50);
    connect(&m_coalesce, &QTimer::timeout, this, &SimReader::refresh);

    // Follow ofono coming and going.
    auto *watcher = new QDBusServiceWatcher(kService, m_bus,
                                            QDBusServiceWatcher::WatchForOwnerChange, this);
    connect(watcher, &QDBusServiceWatcher::serviceOwnerChanged, this,
            [this](const QString &, const QString &, const QString &) { scheduleRefresh(); });

    // Modems appearing or disappearing.
    m_bus.connect(kService, QStringLiteral("/"), kManager, QStringLiteral("ModemAdded"),
                  this, SLOT(scheduleRefresh()));
    m_bus.connect(kService, QStringLiteral("/"), kManager, QStringLiteral("ModemRemoved"),
                  this, SLOT(scheduleRefresh()));

    refresh();
}

void SimReader::scheduleRefresh()
{
    m_coalesce.start();
}

QVariant SimReader::call(const QString &path, const QString &iface, const QString &method)
{
    QDBusMessage msg = QDBusMessage::createMethodCall(kService, path, iface, method);
    QDBusMessage reply = m_bus.call(msg, QDBus::Block, 3000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return QVariant();
    return unwrap(reply.arguments().first());
}

QVariantMap SimReader::properties(const QString &path, const QString &iface)
{
    return call(path, iface, QStringLiteral("GetProperties")).toMap();
}

void SimReader::watchPath(const QString &path)
{
    if (m_watched.contains(path))
        return;
    m_watched.insert(path);
    for (const QString &iface : {kModem, kSim, kNetReg})
        m_bus.connect(kService, path, iface, QStringLiteral("PropertyChanged"),
                      this, SLOT(scheduleRefresh()));
}

void SimReader::refresh()
{
    QVariantList modems;
    m_ofonoPresent = m_bus.interface() && m_bus.interface()->isServiceRegistered(kService).value();

    if (!m_ofonoPresent) {
        m_status = QStringLiteral("ofono isn't running on the system bus.");
        m_modems = modems;
        emit changed();
        return;
    }

    const QVariant got = call(QStringLiteral("/"), kManager, QStringLiteral("GetModems"));
    const QVariantList raw = got.toList();
    for (const QVariant &entry : raw) {
        const QVariantList pair = entry.toList(); // [ objectpath, a{sv} ]
        if (pair.size() != 2)
            continue;
        const QString path = pair.at(0).toString();
        watchPath(path);
        modems << buildModem(path, pair.at(1).toMap());
    }

    m_modems = modems;
    if (modems.isEmpty())
        m_status = QStringLiteral("ofono is running, but reports no modem.");
    else
        m_status = QString();
    emit changed();
}

QVariantMap SimReader::buildModem(const QString &path, const QVariantMap &modemProps)
{
    QVariantMap m;
    m.insert(QStringLiteral("path"), path);

    const QStringList interfaces = modemProps.value(QStringLiteral("Interfaces")).toStringList();
    const bool hasSim = interfaces.contains(kSim);
    const bool hasNet = interfaces.contains(kNetReg);
    bool simAuth = false;
    for (const QString &i : interfaces)
        if (i.contains(QStringLiteral("SimAuth")) || i.contains(QStringLiteral("GbaAuth")))
            simAuth = true;

    const QString model = str(modemProps, "Model").isEmpty()
                              ? str(modemProps, "Name") : str(modemProps, "Model");
    m.insert(QStringLiteral("model"), model);
    m.insert(QStringLiteral("imei"), str(modemProps, "Serial"));
    m.insert(QStringLiteral("online"), modemProps.value(QStringLiteral("Online")).toBool());
    m.insert(QStringLiteral("powered"), modemProps.value(QStringLiteral("Powered")).toBool());
    m.insert(QStringLiteral("interfaces"), interfaces);
    m.insert(QStringLiteral("simAuth"), simAuth);

    QVariantList groups;

    // --- SIM ---
    const QVariantMap sim = hasSim ? properties(path, kSim) : QVariantMap();
    const bool present = sim.value(QStringLiteral("Present")).toBool();
    m.insert(QStringLiteral("present"), present);

    const QString imsi = str(sim, "SubscriberIdentity");
    const QString iccid = str(sim, "CardIdentifier");
    const QString simMcc = str(sim, "MobileCountryCode");
    const QString simMnc = str(sim, "MobileNetworkCode");

    QVariantList simRows;
    simRows << row(QStringLiteral("SIM present"), present ? QStringLiteral("yes") : QStringLiteral("no"));
    if (present) {
        if (!imsi.isEmpty())
            simRows << row(QStringLiteral("IMSI"), imsi, true);
        if (!iccid.isEmpty())
            simRows << row(QStringLiteral("ICCID"), iccid, true);
        if (!simMcc.isEmpty() || !simMnc.isEmpty())
            simRows << row(QStringLiteral("Home PLMN (MCC/MNC)"),
                           simMcc + QStringLiteral(" / ") + simMnc, true);
        const QString spn = str(sim, "ServiceProviderName");
        if (!spn.isEmpty())
            simRows << row(QStringLiteral("Service provider"), spn);
        const QStringList numbers = sim.value(QStringLiteral("SubscriberNumbers")).toStringList();
        if (!numbers.isEmpty())
            simRows << row(QStringLiteral("Phone number (MSISDN)"),
                           numbers.join(QStringLiteral(", ")), true);
        const QString pin = str(sim, "PinRequired");
        if (!pin.isEmpty())
            simRows << row(QStringLiteral("PIN required"), pin);
        const QStringList locked = sim.value(QStringLiteral("LockedPins")).toStringList();
        if (!locked.isEmpty())
            simRows << row(QStringLiteral("Locked PINs"), locked.join(QStringLiteral(", ")));
        const QVariantMap retries = sim.value(QStringLiteral("Retries")).toMap();
        if (!retries.isEmpty()) {
            QStringList parts;
            for (auto it = retries.constBegin(); it != retries.constEnd(); ++it)
                parts << it.key() + QStringLiteral(": ") + QString::number(it.value().toInt());
            simRows << row(QStringLiteral("PIN retries left"), parts.join(QStringLiteral(", ")));
        }
        if (sim.value(QStringLiteral("FixedDialing")).toBool())
            simRows << row(QStringLiteral("Fixed dialling (FDN)"), QStringLiteral("on"));
        if (sim.value(QStringLiteral("BarredDialing")).toBool())
            simRows << row(QStringLiteral("Barred dialling (BDN)"), QStringLiteral("on"));
        const QStringList langs = sim.value(QStringLiteral("PreferredLanguages")).toStringList();
        if (!langs.isEmpty())
            simRows << row(QStringLiteral("Preferred languages"), langs.join(QStringLiteral(", ")));
        const QVariantMap svc = sim.value(QStringLiteral("ServiceNumbers")).toMap();
        for (auto it = svc.constBegin(); it != svc.constEnd(); ++it)
            simRows << row(it.key(), it.value().toString(), true);
    } else if (!hasSim) {
        simRows.clear();
        simRows << row(QStringLiteral("SIM"), QStringLiteral("the modem has no SIM interface"));
    }
    groups << group(QStringLiteral("SIM"), simRows);

    // --- Decoded ---
    if (present && (!imsi.isEmpty() || !iccid.isEmpty())) {
        QVariantList dec;
        if (!imsi.isEmpty()) {
            int mncLen = (simMnc.size() == 2 || simMnc.size() == 3) ? simMnc.size() : 0;
            const QVariantMap d = SimDecode::imsi(imsi, mncLen);
            if (d.value(QStringLiteral("valid")).toBool()) {
                const QString ctry = d.value(QStringLiteral("country")).toString();
                dec << row(QStringLiteral("IMSI · MCC"),
                           d.value(QStringLiteral("mcc")).toString()
                               + (ctry.isEmpty() ? QString() : QStringLiteral(" (") + ctry + QStringLiteral(")")));
                dec << row(QStringLiteral("IMSI · MNC"), d.value(QStringLiteral("mnc")).toString());
                dec << row(QStringLiteral("IMSI · MSIN"), d.value(QStringLiteral("msin")).toString(), true);
                if (!d.value(QStringLiteral("mncLenKnown")).toBool())
                    dec << row(QStringLiteral("If MNC is 3 digits"),
                               d.value(QStringLiteral("mnc3")).toString()
                                   + QStringLiteral(" · MSIN ")
                                   + SimDecode::imsi(imsi, 3).value(QStringLiteral("msin")).toString(), true);
            } else {
                dec << row(QStringLiteral("IMSI"), d.value(QStringLiteral("note")).toString());
            }
        }
        if (!iccid.isEmpty()) {
            const QVariantMap d = SimDecode::iccid(iccid);
            if (d.value(QStringLiteral("valid")).toBool()) {
                dec << row(QStringLiteral("ICCID · industry"),
                           d.value(QStringLiteral("isTelecom")).toBool()
                               ? QStringLiteral("89 (telecom)")
                               : d.value(QStringLiteral("mii")).toString());
                // ICCID country code is an E.164 dialling code (e.g. 358),
                // a different space from the MCC, so it's shown as-is.
                dec << row(QStringLiteral("ICCID · country code"),
                           d.value(QStringLiteral("countryCode")).toString(), true);
                dec << row(QStringLiteral("ICCID · Luhn check"),
                           d.value(QStringLiteral("luhnOk")).toBool()
                               ? QStringLiteral("valid")
                               : QStringLiteral("INVALID (expected ")
                                     + QString::number(d.value(QStringLiteral("expectedCheckDigit")).toInt())
                                     + QStringLiteral(")"));
            } else {
                dec << row(QStringLiteral("ICCID"), d.value(QStringLiteral("note")).toString());
            }
        }
        groups << group(QStringLiteral("Decoded"), dec);
    }

    // --- Network ---
    if (hasNet) {
        const QVariantMap net = properties(path, kNetReg);
        QVariantList netRows;
        const QString status = str(net, "Status");
        if (!status.isEmpty())
            netRows << row(QStringLiteral("Registration"), status);
        const QString name = str(net, "Name");
        if (!name.isEmpty())
            netRows << row(QStringLiteral("Operator"), name);
        const QString tech = str(net, "Technology");
        if (!tech.isEmpty())
            netRows << row(QStringLiteral("Technology"), tech);
        const QString nMcc = str(net, "MobileCountryCode");
        const QString nMnc = str(net, "MobileNetworkCode");
        if (!nMcc.isEmpty() || !nMnc.isEmpty())
            netRows << row(QStringLiteral("Serving MCC/MNC"),
                           nMcc + QStringLiteral(" / ") + nMnc, true);
        if (net.contains(QStringLiteral("LocationAreaCode")))
            netRows << row(QStringLiteral("LAC"),
                           QString::number(net.value(QStringLiteral("LocationAreaCode")).toUInt()), true);
        if (net.contains(QStringLiteral("CellId")))
            netRows << row(QStringLiteral("Cell ID"),
                           QString::number(net.value(QStringLiteral("CellId")).toUInt()), true);
        if (net.contains(QStringLiteral("Strength")))
            netRows << row(QStringLiteral("Signal"),
                           QString::number(net.value(QStringLiteral("Strength")).toUInt()) + QStringLiteral(" %"));
        if (!netRows.isEmpty())
            groups << group(QStringLiteral("Network"), netRows);
    }

    // --- Modem ---
    QVariantList modemRows;
    if (!model.isEmpty())
        modemRows << row(QStringLiteral("Model"), model);
    if (!str(modemProps, "Serial").isEmpty())
        modemRows << row(QStringLiteral("IMEI"), str(modemProps, "Serial"), true);
    modemRows << row(QStringLiteral("Powered"), yesNo(m.value(QStringLiteral("powered")).toBool()));
    modemRows << row(QStringLiteral("Online"), yesNo(m.value(QStringLiteral("online")).toBool()));
    modemRows << row(QStringLiteral("Authentication interface"),
                     simAuth ? QStringLiteral("available (RUN GSM / AKA)")
                             : QStringLiteral("not exposed"));
    groups << group(QStringLiteral("Modem"), modemRows);

    m.insert(QStringLiteral("groups"), groups);
    return m;
}
