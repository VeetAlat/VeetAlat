TARGET = simreader

CONFIG += sailfishapp
QT += dbus

DEFINES += APP_VERSION=\\\"0.1.0\\\"

SOURCES += \
    src/main.cpp \
    src/simreader.cpp \
    src/simdecode.cpp

HEADERS += \
    src/simreader.h \
    src/simdecode.h

DISTFILES += \
    qml/simreader.qml \
    qml/pages/MainPage.qml \
    qml/pages/AboutPage.qml \
    qml/pages/InterfacesPage.qml \
    qml/cover/CoverPage.qml \
    simreader.desktop \
    rpm/simreader.spec \
    README.md

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172
