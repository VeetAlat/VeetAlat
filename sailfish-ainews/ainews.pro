TARGET = ainews

CONFIG += sailfishapp

QT += network

HEADERS += \
    src/network.h

SOURCES += \
    src/main.cpp \
    src/network.cpp

DISTFILES += \
    qml/ainews.qml \
    qml/components/BlockView.qml \
    qml/components/Caption.qml \
    qml/components/Chip.qml \
    qml/components/ChipRow.qml \
    qml/components/CommentText.qml \
    qml/components/ForumTabs.qml \
    qml/components/Paragraph.qml \
    qml/components/PostItem.qml \
    qml/components/QueryView.qml \
    qml/components/TopList.qml \
    qml/cover/CoverPage.qml \
    qml/js/about.js \
    qml/js/cache.js \
    qml/js/forums.js \
    qml/js/html.js \
    qml/js/latex.js \
    qml/js/text.js \
    qml/js/threads.js \
    qml/js/worker.js \
    qml/pages/AboutPage.qml \
    qml/pages/AuthorPage.qml \
    qml/pages/CommentsPage.qml \
    qml/pages/ContentsPage.qml \
    qml/pages/ForumList.qml \
    qml/pages/ForumStore.qml \
    qml/pages/Library.qml \
    qml/pages/MainPage.qml \
    qml/pages/PicturePage.qml \
    qml/pages/PostPage.qml \
    qml/pages/PostQuery.qml \
    qml/pages/SavedPage.qml \
    qml/pages/SearchPage.qml \
    qml/pages/SettingsPage.qml \
    ainews.desktop \
    rpm/ainews.spec

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172
