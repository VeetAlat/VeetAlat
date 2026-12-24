#ifndef NETWORK_H
#define NETWORK_H

#include <QNetworkAccessManager>
#include <QObject>
#include <QQmlNetworkAccessManagerFactory>
#include <QString>

// Every request the app makes says which app is asking, and pictures come
// from the phone when it already has them.
class NetworkAccessManager : public QNetworkAccessManager
{
    Q_OBJECT
public:
    explicit NetworkAccessManager(QObject *parent = nullptr);

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &request,
                                 QIODevice *outgoingData = nullptr) override;
};

class NetworkFactory : public QQmlNetworkAccessManagerFactory
{
public:
    explicit NetworkFactory(const QString &pictureDir) : m_pictureDir(pictureDir) {}
    // Called in the thread that will use the manager.
    QNetworkAccessManager *create(QObject *parent) override;

private:
    const QString m_pictureDir;
};

// Lets the Settings page delete the pictures kept on the phone.
class PictureCache : public QObject
{
    Q_OBJECT
public:
    explicit PictureCache(const QString &dir, QObject *parent = nullptr) : QObject(parent), m_dir(dir) {}
    Q_INVOKABLE void clear() const;

private:
    const QString m_dir;
};

#endif
