import QtQuick 2.0
import Sailfish.Silica 1.0
import org.veetalat.simreader 1.0
import "pages"
import "cover"

ApplicationWindow {
    id: app

    // The one reader, shared by the pages and the cover.
    property SimReader reader: SimReader { }

    initialPage: Component { MainPage { reader: app.reader } }
    cover: Component { CoverPage { reader: app.reader } }
    allowedOrientations: Orientation.All
}
