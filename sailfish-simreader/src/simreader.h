#ifndef SIMREADER_H
#define SIMREADER_H

#include <QDBusConnection>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>

// Reads the SIM(s) the phone has, through ofono on the D-Bus system bus
// (the same place the dialer and Settings read them). Everything it shows
// is what the card already reports over the standard interface: no secret
// key material is read (the Ki never leaves the card), and it writes
// nothing. For tests, DBUS_SYSTEM_BUS_ADDRESS points it at a fake ofono.
//
// It exposes one list, `modems`, each entry a map the QML renders as-is:
//   path, model, imei, present, online, powered, interfaces (list),
//   simAuth (bool), and `groups`: a list of { title, rows: [{label, value,
//   mono}] } already laid out for display, with the identifiers decoded.
class SimReader : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool ofonoPresent READ ofonoPresent NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QVariantList modems READ modems NOTIFY changed)

public:
    explicit SimReader(QObject *parent = nullptr);

    bool ofonoPresent() const { return m_ofonoPresent; }
    QString status() const { return m_status; }
    QVariantList modems() const { return m_modems; }

public slots:
    void refresh();

signals:
    void changed();

private slots:
    void scheduleRefresh();

private:
    void watchPath(const QString &path);
    QVariant call(const QString &path, const QString &iface, const QString &method);
    QVariantMap properties(const QString &path, const QString &iface);
    QVariantMap buildModem(const QString &path, const QVariantMap &modemProps);

    QDBusConnection m_bus;
    bool m_ofonoPresent = false;
    QString m_status;
    QVariantList m_modems;
    QSet<QString> m_watched;
    QTimer m_coalesce;
};

#endif // SIMREADER_H
