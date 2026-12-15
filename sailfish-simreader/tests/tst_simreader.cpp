// Tests for SimReader (the ofono D-Bus backend) and SimDecode (pure
// identifier decoding). SimDecode is checked directly. SimReader is driven
// against a small C++ "fake ofono" that owns org.ofono on a private system
// bus (DBUS_SYSTEM_BUS_ADDRESS), the same trick nr-mode uses — but written
// in C++ because this SDK's python has no dbus module.
//
// The fake runs in its OWN thread: SimReader makes *blocking* D-Bus calls
// (QDBus::Block), and a blocking call to a service living in the same thread
// would deadlock, so the service must be serviced by a different thread.

// No QtTest: the i486 SDK target doesn't ship qttest-devel and the repo
// can't be refreshed here to add it, so this carries its own tiny harness
// over QtCore + QtDBus only.

#include "simdecode.h"
#include "simreader.h"

#include <QCoreApplication>
#include <QDebug>
#include <QDBusAbstractAdaptor>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusError>
#include <QDBusMetaType>
#include <QDBusObjectPath>
#include <QDBusVariant>
#include <QElapsedTimer>
#include <QHash>
#include <QMutex>
#include <QThread>
#include <QVariantMap>
#include <QWaitCondition>

#include <cstdio>

// ---------------------------------------------------------------------------
// Minimal check harness
// ---------------------------------------------------------------------------
static int g_checks = 0;
static int g_failed = 0;

static void checkTrue(bool ok, const char *expr, const char *file, int line)
{
    ++g_checks;
    if (ok)
        return;
    ++g_failed;
    printf("FAIL %s:%d  %s\n", file, line, expr);
    fflush(stdout);
}

static void checkEq(const QString &a, const QString &b, const char *ea,
                    const char *eb, const char *file, int line)
{
    ++g_checks;
    if (a == b)
        return;
    ++g_failed;
    printf("FAIL %s:%d  %s == %s\n       got: \"%s\"  want: \"%s\"\n", file, line,
           ea, eb, a.toUtf8().constData(), b.toUtf8().constData());
    fflush(stdout);
}

static void checkEq(int a, int b, const char *ea, const char *eb,
                    const char *file, int line)
{
    ++g_checks;
    if (a == b)
        return;
    ++g_failed;
    printf("FAIL %s:%d  %s == %s\n       got: %d  want: %d\n", file, line, ea, eb, a, b);
    fflush(stdout);
}

#define CHECK(cond) checkTrue((cond), #cond, __FILE__, __LINE__)
#define CHECK_EQ(a, b) checkEq((a), (b), #a, #b, __FILE__, __LINE__)

static void spin(int ms)
{
    QElapsedTimer t;
    t.start();
    do {
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        QThread::msleep(5);
    } while (t.elapsed() < ms);
}

template <class Pred>
static bool waitFor(Pred pred, int ms)
{
    QElapsedTimer t;
    t.start();
    while (t.elapsed() < ms) {
        if (pred())
            return true;
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        QThread::msleep(5);
    }
    return pred();
}

// ---------------------------------------------------------------------------
// a(oa{sv}) — what Manager.GetModems returns
// ---------------------------------------------------------------------------
struct OfonoObject {
    QDBusObjectPath path;
    QVariantMap props;
};
Q_DECLARE_METATYPE(OfonoObject)
typedef QList<OfonoObject> OfonoObjectList;
Q_DECLARE_METATYPE(OfonoObjectList)

QDBusArgument &operator<<(QDBusArgument &arg, const OfonoObject &o)
{
    arg.beginStructure();
    arg << o.path << o.props;
    arg.endStructure();
    return arg;
}
const QDBusArgument &operator>>(const QDBusArgument &arg, OfonoObject &o)
{
    arg.beginStructure();
    arg >> o.path >> o.props;
    arg.endStructure();
    return arg;
}

// ---------------------------------------------------------------------------
// A fake modem: holds the three property maps and three ofono interfaces.
// ---------------------------------------------------------------------------
class FakeModem : public QObject
{
    Q_OBJECT
public:
    FakeModem(const QString &path, const QVariantMap &modem,
              const QVariantMap &sim, const QVariantMap &net,
              bool hasSim, bool hasNet, QObject *parent = nullptr)
        : QObject(parent), m_path(path), m_modem(modem), m_sim(sim),
          m_net(net), m_hasSim(hasSim), m_hasNet(hasNet) {}

    QString path() const { return m_path; }
    bool hasSim() const { return m_hasSim; }
    bool hasNet() const { return m_hasNet; }
    QVariantMap modemProps() const { return m_modem; }
    QVariantMap simProps() const { return m_sim; }
    QVariantMap netProps() const { return m_net; }

public slots:
    // Runs in the fake's thread (invoked queued): update a SIM property and
    // announce it the way ofono does.
    void setSimProperty(const QString &key, const QVariant &value)
    {
        m_sim.insert(key, value);
        emit simChanged(key, QDBusVariant(value));
    }

signals:
    void simChanged(const QString &name, const QDBusVariant &value);

private:
    QString m_path;
    QVariantMap m_modem, m_sim, m_net;
    bool m_hasSim, m_hasNet;
};

// --- org.ofono.Modem --------------------------------------------------------
class ModemAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.ofono.Modem")
public:
    explicit ModemAdaptor(FakeModem *m) : QDBusAbstractAdaptor(m), m_m(m) {}
public slots:
    QVariantMap GetProperties() { return m_m->modemProps(); }
signals:
    void PropertyChanged(const QString &name, const QDBusVariant &value);
private:
    FakeModem *m_m;
};

// --- org.ofono.SimManager ---------------------------------------------------
class SimAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.ofono.SimManager")
public:
    explicit SimAdaptor(FakeModem *m) : QDBusAbstractAdaptor(m), m_m(m)
    {
        connect(m, &FakeModem::simChanged, this, &SimAdaptor::PropertyChanged);
    }
public slots:
    QVariantMap GetProperties() { return m_m->simProps(); }
signals:
    void PropertyChanged(const QString &name, const QDBusVariant &value);
private:
    FakeModem *m_m;
};

// --- org.ofono.NetworkRegistration -----------------------------------------
class NetRegAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.ofono.NetworkRegistration")
public:
    explicit NetRegAdaptor(FakeModem *m) : QDBusAbstractAdaptor(m), m_m(m) {}
public slots:
    QVariantMap GetProperties() { return m_m->netProps(); }
signals:
    void PropertyChanged(const QString &name, const QDBusVariant &value);
private:
    FakeModem *m_m;
};

// --- org.ofono.Manager, on the root object ---------------------------------
class FakeManager : public QObject
{
    Q_OBJECT
public:
    explicit FakeManager(const QList<FakeModem *> &modems, QObject *parent = nullptr)
        : QObject(parent), m_modems(modems) {}
    OfonoObjectList modemList() const
    {
        OfonoObjectList out;
        for (FakeModem *m : m_modems) {
            OfonoObject o;
            o.path = QDBusObjectPath(m->path());
            o.props = m->modemProps();
            out << o;
        }
        return out;
    }
private:
    QList<FakeModem *> m_modems;
};

class ManagerAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.ofono.Manager")
public:
    explicit ManagerAdaptor(FakeManager *m) : QDBusAbstractAdaptor(m), m_m(m) {}
public slots:
    OfonoObjectList GetModems() { return m_m->modemList(); }
signals:
    void ModemAdded(const QDBusObjectPath &path, const QVariantMap &props);
    void ModemRemoved(const QDBusObjectPath &path);
private:
    FakeManager *m_m;
};

// ---------------------------------------------------------------------------
// The fake service, living in its own thread.
// ---------------------------------------------------------------------------
struct ModemDef {
    QString path;
    QVariantMap modem, sim, net;
    bool hasSim = true;
    bool hasNet = false;
};

class FakeOfono : public QThread
{
    Q_OBJECT
public:
    FakeOfono(const QString &address, const QList<ModemDef> &defs)
        : m_address(address), m_defs(defs) {}

    bool waitReady(int ms)
    {
        QMutexLocker lock(&m_mutex);
        if (m_ready)
            return m_ok;
        m_cond.wait(&m_mutex, ms);
        return m_ok;
    }

    // Change a SIM property from the test thread; blocks until the fake
    // thread has applied it and emitted PropertyChanged.
    void mutateSim(const QString &path, const QString &key, const QVariant &value)
    {
        FakeModem *m = m_byPath.value(path, nullptr);
        if (!m)
            return;
        QMetaObject::invokeMethod(m, "setSimProperty", Qt::BlockingQueuedConnection,
                                  Q_ARG(QString, key), Q_ARG(QVariant, value));
    }

    void stop()
    {
        quit();
        wait(2000);
    }

protected:
    void run() override
    {
        bool ok = false;
        {
            QDBusConnection conn = QDBusConnection::connectToBus(m_address, "fakeofono");
            if (!conn.isConnected())
                printf("DIAG: fake not connected: %s\n",
                       conn.lastError().message().toUtf8().constData());
            if (conn.isConnected()) {
                QList<FakeModem *> modems;
                for (const ModemDef &d : m_defs) {
                    FakeModem *m = new FakeModem(d.path, d.modem, d.sim, d.net,
                                                 d.hasSim, d.hasNet);
                    new ModemAdaptor(m);
                    if (d.hasSim)
                        new SimAdaptor(m);
                    if (d.hasNet)
                        new NetRegAdaptor(m);
                    conn.registerObject(d.path, m, QDBusConnection::ExportAdaptors);
                    modems << m;
                    m_byPath.insert(d.path, m);
                    m_owned << m;
                }
                FakeManager *mgr = new FakeManager(modems);
                new ManagerAdaptor(mgr);
                m_owned << mgr;
                conn.registerObject(QStringLiteral("/"), mgr,
                                    QDBusConnection::ExportAdaptors);
                ok = conn.registerService(QStringLiteral("org.ofono"));
                if (!ok)
                    printf("DIAG: registerService failed: %s\n",
                           conn.lastError().message().toUtf8().constData());
            }
            {
                QMutexLocker lock(&m_mutex);
                m_ready = true;
                m_ok = ok;
                m_cond.wakeAll();
            }
            if (ok)
                exec(); // service calls until stop()
            qDeleteAll(m_owned);
            m_owned.clear();
        }
        QDBusConnection::disconnectFromBus(QStringLiteral("fakeofono"));
    }

private:
    QString m_address;
    QList<ModemDef> m_defs;
    QHash<QString, FakeModem *> m_byPath;
    QList<QObject *> m_owned;
    QMutex m_mutex;
    QWaitCondition m_cond;
    bool m_ready = false;
    bool m_ok = false;
};

// ---------------------------------------------------------------------------
// Test helpers
// ---------------------------------------------------------------------------
static QVariantMap modemByPath(const SimReader &r, const QString &path)
{
    for (const QVariant &v : r.modems()) {
        const QVariantMap m = v.toMap();
        if (m.value("path").toString() == path)
            return m;
    }
    return QVariantMap();
}

// Find a row value (by label) in a modem's display groups.
static QString rowValue(const QVariantMap &modem, const QString &group,
                        const QString &label)
{
    for (const QVariant &gv : modem.value("groups").toList()) {
        const QVariantMap g = gv.toMap();
        if (g.value("title").toString() != group)
            continue;
        for (const QVariant &rv : g.value("rows").toList()) {
            const QVariantMap row = rv.toMap();
            if (row.value("label").toString() == label)
                return row.value("value").toString();
        }
    }
    return QString();
}

// ---------------------------------------------------------------------------
// Pure SimDecode checks (no bus needed)
// ---------------------------------------------------------------------------
static void imsi_finland()
{
    const QVariantMap d = SimDecode::imsi(QStringLiteral("244120123456789"), 2);
    CHECK(d.value("valid").toBool());
    CHECK_EQ(d.value("mcc").toString(), QStringLiteral("244"));
    CHECK_EQ(d.value("country").toString(), QStringLiteral("Finland"));
    CHECK_EQ(d.value("mnc").toString(), QStringLiteral("12"));
    CHECK_EQ(d.value("msin").toString(), QStringLiteral("0123456789"));
    CHECK(d.value("mncLenKnown").toBool());
}

static void imsi_nanp_threeDigitMnc()
{
    // A US MCC: the MNC length isn't in the IMSI, but NANP uses 3 digits.
    const QVariantMap d = SimDecode::imsi(QStringLiteral("310150123456789"), 0);
    CHECK(d.value("valid").toBool());
    CHECK_EQ(d.value("mcc").toString(), QStringLiteral("310"));
    CHECK_EQ(d.value("country").toString(), QStringLiteral("United States"));
    CHECK_EQ(d.value("mncLen").toInt(), 3);
    CHECK_EQ(d.value("mnc").toString(), QStringLiteral("150"));
}

static void imsi_rejectsJunk()
{
    const QVariantMap d = SimDecode::imsi(QStringLiteral("12345"), 0);
    CHECK(!d.value("valid").toBool());
    CHECK(d.value("note").toString().contains(QStringLiteral("6")));
}

static void iccid_validLuhn()
{
    const QString base = QStringLiteral("89358120999000000");  // 17 digits
    const int chk = SimDecode::luhnCheckDigit(base);
    const QString iccid = base + QString::number(chk);          // 18 digits
    const QVariantMap d = SimDecode::iccid(iccid);
    CHECK(d.value("valid").toBool());
    CHECK(d.value("isTelecom").toBool());
    CHECK_EQ(d.value("mii").toString(), QStringLiteral("89"));
    CHECK_EQ(d.value("countryCode").toString(), QStringLiteral("358"));
    CHECK(d.value("luhnOk").toBool());
}

static void iccid_badLuhn()
{
    const QString base = QStringLiteral("89358120999000000");
    const int chk = SimDecode::luhnCheckDigit(base);
    const int wrong = (chk + 1) % 10;
    const QVariantMap d = SimDecode::iccid(base + QString::number(wrong));
    CHECK(d.value("valid").toBool());
    CHECK(!d.value("luhnOk").toBool());
    CHECK_EQ(d.value("expectedCheckDigit").toInt(), chk);
}

static void iccid_stripsTrailingF()
{
    const QString base = QStringLiteral("89358120999000000");
    const QString iccid = base + QString::number(SimDecode::luhnCheckDigit(base));
    const QVariantMap d = SimDecode::iccid(iccid + QStringLiteral("F"));
    CHECK_EQ(d.value("length").toInt(), iccid.size());
    CHECK(d.value("luhnOk").toBool());
}

static void luhn_knownVectors()
{
    // Classic Luhn example: 7992739871 -> check digit 3.
    CHECK_EQ(SimDecode::luhnCheckDigit(QStringLiteral("7992739871")), 3);
    CHECK(SimDecode::luhnValid(QStringLiteral("79927398713")));
    CHECK(!SimDecode::luhnValid(QStringLiteral("79927398710")));
}

// ---------------------------------------------------------------------------
// Backend over the fake bus
// ---------------------------------------------------------------------------
static FakeOfono *g_fake = nullptr;
static SimReader *g_reader = nullptr;
static QString g_iccid0; // the valid ICCID built for modem0

static bool setup()
{
    const QString addr = QString::fromLocal8Bit(qgetenv("DBUS_SYSTEM_BUS_ADDRESS"));
    if (addr.isEmpty()) {
        printf("FAIL: DBUS_SYSTEM_BUS_ADDRESS must point at the private bus\n");
        return false;
    }

    qDBusRegisterMetaType<OfonoObject>();
    qDBusRegisterMetaType<OfonoObjectList>();

    // Build a valid ICCID for the full SIM.
    const QString base = QStringLiteral("89244000000001234");
    g_iccid0 = base + QString::number(SimDecode::luhnCheckDigit(base));

    QList<ModemDef> defs;

    // modem0: a full, registered 5G test SIM (Finland, MNC 12).
    {
        ModemDef d;
        d.path = QStringLiteral("/modem0");
        d.hasSim = true;
        d.hasNet = true;
        d.modem.insert("Interfaces", QStringList{"org.ofono.SimManager",
                                                 "org.ofono.NetworkRegistration",
                                                 "org.ofono.SimAuthentication"});
        d.modem.insert("Model", QStringLiteral("Fake 5G Modem"));
        d.modem.insert("Serial", QStringLiteral("490154203237518"));
        d.modem.insert("Online", true);
        d.modem.insert("Powered", true);
        d.sim.insert("Present", true);
        d.sim.insert("SubscriberIdentity", QStringLiteral("244120123456789"));
        d.sim.insert("CardIdentifier", g_iccid0);
        d.sim.insert("MobileCountryCode", QStringLiteral("244"));
        d.sim.insert("MobileNetworkCode", QStringLiteral("12"));
        d.sim.insert("ServiceProviderName", QStringLiteral("Test Telecom"));
        d.sim.insert("SubscriberNumbers", QStringList{"+358401234567"});
        d.sim.insert("PinRequired", QStringLiteral("none"));
        d.net.insert("Status", QStringLiteral("registered"));
        d.net.insert("Name", QStringLiteral("Test Telecom"));
        d.net.insert("Technology", QStringLiteral("lte"));
        d.net.insert("MobileCountryCode", QStringLiteral("244"));
        d.net.insert("MobileNetworkCode", QStringLiteral("12"));
        d.net.insert("Strength", QVariant::fromValue<uchar>(62));            // 'y'
        d.net.insert("LocationAreaCode", QVariant::fromValue<quint16>(4660)); // 'q'
        d.net.insert("CellId", QVariant::fromValue<quint32>(12345678));       // 'u'
        defs << d;
    }

    // modem1: card slot with no card in it.
    {
        ModemDef d;
        d.path = QStringLiteral("/modem1");
        d.hasSim = true;
        d.hasNet = false;
        d.modem.insert("Interfaces", QStringList{"org.ofono.SimManager"});
        d.modem.insert("Name", QStringLiteral("Fake Modem 2"));
        d.modem.insert("Serial", QStringLiteral("350000000000006"));
        d.modem.insert("Online", false);
        d.modem.insert("Powered", true);
        d.sim.insert("Present", false);
        defs << d;
    }

    // modem2: a card present but PIN-locked.
    {
        ModemDef d;
        d.path = QStringLiteral("/modem2");
        d.hasSim = true;
        d.hasNet = false;
        d.modem.insert("Interfaces", QStringList{"org.ofono.SimManager"});
        d.modem.insert("Model", QStringLiteral("Fake Modem 3"));
        d.modem.insert("Serial", QStringLiteral("350000000000014"));
        d.modem.insert("Online", false);
        d.modem.insert("Powered", true);
        d.sim.insert("Present", true);
        d.sim.insert("PinRequired", QStringLiteral("pin"));
        d.sim.insert("LockedPins", QStringList{"pin"});
        QVariantMap retries;
        retries.insert("pin", QVariant::fromValue<uchar>(3));
        d.sim.insert("Retries", retries);
        defs << d;
    }

    g_fake = new FakeOfono(addr, defs);
    g_fake->start();
    if (!g_fake->waitReady(5000)) {
        printf("FAIL: fake ofono failed to own org.ofono\n");
        return false;
    }

    g_reader = new SimReader(nullptr);
    spin(300); // let the constructor's initial refresh settle
    return true;
}

static void teardown()
{
    delete g_reader;
    g_reader = nullptr;
    if (g_fake) {
        g_fake->stop();
        delete g_fake;
        g_fake = nullptr;
    }
}

static void ofonoPresentAndModemCount()
{
    CHECK(g_reader->ofonoPresent());
    CHECK(g_reader->status().isEmpty());
    CHECK_EQ(g_reader->modems().size(), 3);
}

static void fullSim_decodedAndNetwork()
{
    const QVariantMap m = modemByPath(*g_reader, QStringLiteral("/modem0"));
    CHECK(!m.isEmpty());
    CHECK(m.value("present").toBool());
    CHECK(m.value("simAuth").toBool());
    CHECK_EQ(m.value("model").toString(), QStringLiteral("Fake 5G Modem"));

    CHECK_EQ(rowValue(m, "SIM", "IMSI"), QStringLiteral("244120123456789"));
    CHECK_EQ(rowValue(m, "SIM", "ICCID"), g_iccid0);
    CHECK_EQ(rowValue(m, "SIM", "Service provider"), QStringLiteral("Test Telecom"));
    CHECK_EQ(rowValue(m, "SIM", "Phone number (MSISDN)"), QStringLiteral("+358401234567"));

    CHECK(rowValue(m, "Decoded", "IMSI · MCC").contains(QStringLiteral("Finland")));
    CHECK_EQ(rowValue(m, "Decoded", "IMSI · MNC"), QStringLiteral("12"));
    CHECK(rowValue(m, "Decoded", "ICCID · Luhn check").contains(QStringLiteral("valid")));

    CHECK_EQ(rowValue(m, "Network", "Operator"), QStringLiteral("Test Telecom"));
    CHECK_EQ(rowValue(m, "Network", "Technology"), QStringLiteral("lte"));
    CHECK_EQ(rowValue(m, "Network", "Signal"), QStringLiteral("62 %"));
    CHECK_EQ(rowValue(m, "Network", "Cell ID"), QStringLiteral("12345678"));
}

static void noSim_reportsAbsent()
{
    const QVariantMap m = modemByPath(*g_reader, QStringLiteral("/modem1"));
    CHECK(!m.isEmpty());
    CHECK(!m.value("present").toBool());
    CHECK_EQ(rowValue(m, "SIM", "SIM present"), QStringLiteral("no"));
}

static void lockedPin_showsRetries()
{
    const QVariantMap m = modemByPath(*g_reader, QStringLiteral("/modem2"));
    CHECK(!m.isEmpty());
    CHECK(m.value("present").toBool());
    CHECK_EQ(rowValue(m, "SIM", "PIN required"), QStringLiteral("pin"));
    CHECK(rowValue(m, "SIM", "PIN retries left").contains(QStringLiteral("pin: 3")));
}

static void liveUpdate_cardInserted()
{
    // modem1 had no card; insert one and announce it like ofono does.
    g_fake->mutateSim(QStringLiteral("/modem1"), QStringLiteral("SubscriberIdentity"),
                      QStringLiteral("244120000000001"));
    g_fake->mutateSim(QStringLiteral("/modem1"), QStringLiteral("MobileNetworkCode"),
                      QStringLiteral("12"));
    g_fake->mutateSim(QStringLiteral("/modem1"), QStringLiteral("Present"), true);

    // SimReader coalesces PropertyChanged over 50 ms, then re-reads.
    const bool present = waitFor([] {
        return modemByPath(*g_reader, QStringLiteral("/modem1")).value("present").toBool();
    }, 3000);
    CHECK(present);
    const QVariantMap m = modemByPath(*g_reader, QStringLiteral("/modem1"));
    CHECK_EQ(rowValue(m, "SIM", "IMSI"), QStringLiteral("244120000000001"));
    CHECK(rowValue(m, "Decoded", "IMSI · MCC").contains(QStringLiteral("Finland")));
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);

    // Pure decoding — no bus required.
    imsi_finland();
    imsi_nanp_threeDigitMnc();
    imsi_rejectsJunk();
    iccid_validLuhn();
    iccid_badLuhn();
    iccid_stripsTrailingF();
    luhn_knownVectors();

    // Backend against the fake ofono.
    if (setup()) {
        ofonoPresentAndModemCount();
        fullSim_decodedAndNetwork();
        noSim_reportsAbsent();
        lockedPin_showsRetries();
        liveUpdate_cardInserted();
        teardown();
    } else {
        ++g_failed;
    }

    const char *verdict = g_failed ? "FAIL" : "PASS";
    printf("%s: %d checks, %d failure(s)\n", verdict, g_checks, g_failed);
    return g_failed ? 1 : 0;
}

#include "tst_simreader.moc"
