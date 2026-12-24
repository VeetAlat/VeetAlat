#include "network.h"

#include <QCoreApplication>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QNetworkDiskCache>
#include <QNetworkRequest>
#include <QThread>

static const qint64 PICTURE_CACHE_BYTES = 60 * 1024 * 1024;

NetworkAccessManager::NetworkAccessManager(QObject *parent)
    : QNetworkAccessManager(parent)
{
}

QNetworkReply *NetworkAccessManager::createRequest(Operation op, const QNetworkRequest &request,
                                                   QIODevice *outgoingData)
{
    QNetworkRequest r(request);
    r.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("AINews (Sailfish OS app)"));
    // Qt's XMLHttpRequest adds ";charset=UTF-8" to the type, and the forums
    // answer that with error 400. JSON is always UTF-8 anyway.
    if (op == PostOperation) {
        r.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    }
    if (cache() && op == GetOperation) {
        r.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::PreferCache);
    }
    return QNetworkAccessManager::createRequest(op, r, outgoingData);
}

QNetworkAccessManager *NetworkFactory::create(QObject *parent)
{
    NetworkAccessManager *manager = new NetworkAccessManager(parent);
    // Pictures load in a thread of their own; only its manager gets the
    // disk cache, so there's never more than one user of the directory.
    if (QThread::currentThread() != QCoreApplication::instance()->thread()) {
        QNetworkDiskCache *cache = new QNetworkDiskCache(manager);
        cache->setCacheDirectory(m_pictureDir);
        cache->setMaximumCacheSize(PICTURE_CACHE_BYTES);
        manager->setCache(cache);
    }
    return manager;
}

void PictureCache::clear() const
{
    if (m_dir.isEmpty() || !QDir(m_dir).exists()) {
        return;
    }
    QDirIterator it(m_dir, QDir::Files | QDir::NoSymLinks, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        QFile::remove(it.next());
    }
}
