import QtQuick 2.0
import Sailfish.Silica 1.0
import "pages"
import "cover"

ApplicationWindow {
    id: app

    // Named "...Object", not "library": pages have a "library" property, and
    // "MainPage { library: library }" would bind the page to its own empty
    // property instead of this object.
    Library {
        id: libraryObject
        server: serverOverride      // from main.cpp, empty unless testing
        pages: pageStack
    }
    ForumStore {
        id: lessWrongStore
        library: libraryObject
        forumKey: "lw"
    }
    ForumStore {
        id: alignmentStore
        library: libraryObject
        forumKey: "af"
    }

    initialPage: Component {
        MainPage {
            library: libraryObject
            stores: [lessWrongStore, alignmentStore]
        }
    }
    cover: Component {
        CoverPage { stores: [lessWrongStore, alignmentStore] }
    }
    allowedOrientations: defaultAllowedOrientations
}
