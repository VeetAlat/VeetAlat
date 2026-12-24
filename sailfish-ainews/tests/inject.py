#!/usr/bin/env python3
"""Turns a copy of the app into its test build: inject.py APPDIR TEST.qml

Adds the test's QML to the main window, and makes the app arrange its rows,
columns and lists regularly. Qt does that while drawing, and in the SDK,
without a window, nothing is ever drawn.
"""
import os
import shutil
import sys

app, test = sys.argv[1:3]
name = os.path.splitext(os.path.basename(test))[0]
shutil.copy(test, os.path.join(app, "qml", name + ".qml"))


def change(path, old, new):
    path = os.path.join(app, path)
    with open(path) as f:
        text = f.read()
    assert text.count(old) == 1, (path, old)
    with open(path, "w") as f:
        f.write(text.replace(old, new))


change("qml/ainews.qml", "    allowedOrientations: defaultAllowedOrientations\n}", """
    allowedOrientations: defaultAllowedOrientations
    %s {
        library: libraryObject; stores: [lessWrongStore, alignmentStore]
        pages: pageStack; server: serverOverride
    }
}""" % name)
change("src/main.cpp", "    const int result = app->exec();", """
    QTimer arrange;
    QObject::connect(&arrange, &QTimer::timeout, [&view]() {
        QQuickWindowPrivate::get(view.data())->polishItems();
    });
    arrange.start(16);
    const int result = app->exec();""")
change("src/main.cpp", "#include <QDir>", "#include <QTimer>\n#include <private/qquickwindow_p.h>\n#include <QDir>")
change("ainews.pro", "QT += network", "QT += network quick-private")
