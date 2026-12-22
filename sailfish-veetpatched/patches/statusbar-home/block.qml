
    // StatusBar (VeetPatched): the same black bar over the notch on the home screen.
    // Loaded from its own file, so if it fails the home screen still works.
    Loader {
        property Item hostLayer: homescreen
        // Shown while the home screen's own status bar is on display...
        property bool hostShows: statusBar.updatesEnabled
        // ...which fades out while the bar shows.
        property Item homeStatusBar: statusBar

        parent: statusBar.parent
        width: parent ? parent.width : 0
        source: "file:///usr/share/veetpatched/patches/statusbar/NotchStatusBar.qml"
    }
