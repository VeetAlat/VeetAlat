TEMPLATE = app
TARGET = tst_simreader

QT = core dbus
QT -= gui
CONFIG += console c++11
CONFIG -= app_bundle

INCLUDEPATH += ../src

SOURCES += \
    tst_simreader.cpp \
    ../src/simreader.cpp \
    ../src/simdecode.cpp

HEADERS += \
    ../src/simreader.h \
    ../src/simdecode.h
