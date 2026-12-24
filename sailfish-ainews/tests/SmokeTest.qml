import QtQuick 2.6
import Sailfish.Silica 1.0

// Injected into a copy of the app by tests/sdk-smoke-test.sh (never
// shipped). The app runs without a window against tests/fake-forum.py, so
// real requests happen, on the app's real page stack.
//
// Run 1 goes through everything. Run 2 (a restart) checks what the app is
// to remember: the tab, the sort, the saved post and its place, the marks.
Item {
    id: smoke

    property var library
    property var stores: []
    property var pages
    property string server
    property int step: 0
    property int waited: 0
    property int failures: 0
    property bool secondRun: false
    property string opened: ""
    property var page: pages ? pages.currentPage : null
    // The SDK's screen is 240 x 320: give every page a phone's size.
    onPageChanged: if (page) { page.width = 540; page.height = 1170 }
    property var kept: ({})

    function check(name, ok) {
        console.log((ok ? "SMOKE PASS " : "SMOKE FAIL ") + name)
        if (!ok) failures++
    }
    function equal(name, got, wanted) {
        check(name + (String(got) === String(wanted) ? "" : " (got " + got + ", wanted " + wanted + ")"),
              String(got) === String(wanted))
    }
    function finish() {
        ticker.stop()
        console.log("SMOKE DONE failures=" + failures)
        Qt.quit()
    }
    // Every item under this one for which test(item) holds.
    function all(item, test, out) {
        out = out || []
        if (!item) return out
        if (test(item)) out.push(item)
        var kids = item.children || []
        for (var i = 0; i < kids.length; i++) all(kids[i], test, out)
        return out
    }
    function has(item, names) {
        for (var i = 0; i < names.length; i++) if (!item.hasOwnProperty(names[i])) return false
        return true
    }
    function postRows(item) { return all(item, function(x) { return has(x, ["post", "byActivity"]) }) }
    function blockViews(item) { return all(item, function(x) { return has(x, ["block", "quoteDepth"]) }) }
    function commentRows(item) { return all(item, function(x) { return has(x, ["comment", "isFolded"]) }) }
    function texts(item) {
        return all(item, function(x) { return x.hasOwnProperty("text") && x.hasOwnProperty("lineCount") && x.visible })
               .map(function(x) { return x.text }).join("\n")
    }
    function listOf(item) {
        return all(item, function(x) { return x.hasOwnProperty("cacheBuffer") && x.hasOwnProperty("pullDownMenu") })[0]
    }
    function settled() { return pages && !pages.busy }
    function pop() { pages.pop(null, PageStackAction.Immediate) }

    readonly property var lw: stores[0]
    readonly property var af: stores[1]

    // Each entry: what to wait for, then what to do or check.
    readonly property var firstRun: [
        [function() { return page && lw.count === 25 && af.count === 25 && settled() }, function() {
            equal("LessWrong opens on Hot, only about AI", lw.at(0).title, "LW magicAi 0")
            equal("the Alignment Forum has no AI filter", af.at(0).title, "AF magic 0")
            check("a post without a writer is fine", lw.at(4).author === "")
            check("the list draws rows", postRows(page).length > 3)
            var shown = texts(page)
            check("a row tells karma, comments and reading time",
                  shown.indexOf("99 karma") >= 0 && shown.indexOf("1 comment ·") >= 0 && shown.indexOf("2 min read") >= 0)
            check("a row tells all writers", shown.indexOf("Writer & Co 1, Second") >= 0)
            check("a row shows the opening lines, tidied", shown.indexOf("Opening *lines* of post 0. More text.") >= 0)
            check("both tabs are there", shown.indexOf("Alignment Forum") >= 0 && shown.indexOf("AI Alignment Forum") >= 0)
            check("the list starts at its top", page.currentList.atTop)
            lw.loadMore()
        }],
        [function() { return !lw.loadingMore }, function() {
            equal("more posts load, the repeated one only once", lw.count, 49)
            lw.loadMore()
        }],
        [function() { return !lw.loadingMore }, function() {
            check("the end of a list is noticed", lw.atEnd && lw.count === 49)
            lw.select("new")
        }],
        [function() { return lw.count === 25 && !lw.loading }, function() {
            equal("sorting by new asks the forum for it", lw.at(0).title, "LW newAi 0")
            equal("the other tab keeps its own sort", af.sortKey, "hot")
            lw.select("top")
        }],
        [function() { return lw.count === 25 && !lw.loading }, function() {
            equal("top is of the past week at first", lw.at(0).title, "LW topSinceAi 0")
            check("the header says so", texts(page).indexOf("Highest karma of the past week") >= 0)
            lw.selectPeriod("all")
        }],
        [function() { return lw.count === 25 && !lw.loading }, function() {
            equal("top of all time has no start date", lw.at(0).title, "LW topAi 0")
            library.setAiOnly(false)
        }],
        [function() { return lw.count === 25 && !lw.loading }, function() {
            equal("all topics", lw.at(0).title, "LW top 0")
            equal("the AI choice leaves the other tab alone", af.listKey, "af/hot")
            lw.select("active")
        }],
        [function() { return lw.count === 25 && !lw.loading }, function() {
            equal("sorting by activity", lw.at(0).title, "LW recentComments 0")
            check("rows then tell the last comment", texts(page).indexOf("comment, last ") >= 0)
            af.select("curated")
        }],
        [function() { return !af.loading }, function() {
            check("too many requests: says so kindly", af.error.indexOf("short break") >= 0 && af.count === 0)
            af.select("hot")
            equal("back on a kept list, it shows at once", af.count, 25)
            equal("and the old error is gone", af.error, "")
            kept.lw = lw.fetched
            kept.af = af.fetched
            page.refreshAll()
            check("refresh takes both tabs", lw.loading && af.loading)
        }],
        [function() { return !lw.loading && !af.loading }, function() {
            check("both are fresh", lw.fetched > kept.lw && af.fetched > kept.af)
            page.currentTab = 1
        }],
        [function() { return page.currentList.store === af }, function() {
            library.openPost(af.at(2))
        }],
        // ---- A post ----
        [function() { return settled() && page.article && blockViews(page).length > 3 }, function() {
            equal("the whole post loads", page.article.blocks.length, 37)
            equal("with its details from the forum", page.post.title, "Whole post 002")
            check("headed by the forum it was opened from", texts(page).indexOf("Alignment Forum") >= 0)
            check("a linkpost tells where it's from", texts(page).indexOf("Originally at example.org") >= 0)
            check("the post is marked read", library.isRead(af.at(2).id))
            equal("its headings make a table of contents", page.headings.map(function(h) { return h.text }).join("|"),
                  "What a thermostat wants|Sums|Footnotes")
            var first = all(page, function(x) { return x.hasOwnProperty("linkColor") && x.text.indexOf("<b>keeps</b>") >= 0 })[0]
            var links = {}
            for (var y = 0; first && y < first.height; y += 4) {
                for (var x = 0; x < first.width; x += 4) { var l = first.linkAt(x, y); if (l) links[l] = true }
            }
            equal("links can be tapped, with their addresses whole", Object.keys(links).sort().join(" "),
                  "#Sums #fnaa1 https://example.org/a?b=1&c=2 https://www.lesswrong.com/posts/abcdefghijklmnopq/another-post")
            page.follow("#fnaa1")
            check("a footnote opens over the text", texts(page).indexOf("It <i>is</i> a story.") >= 0)
            page.follow("https://example.org/a?b=1&c=2")
            equal("other links go to the browser", opened, "https://example.org/a?b=1&c=2")
            page.goTo(16)
        }],
        [function() { return blockViews(page).some(function(b) { return b.block.t === "table" }) }, function() {
            check("the text moved there", page.placeNow() >= 14)
            check("formulas read as text", texts(page).indexOf("(a+b)/c ≤ ∑ᵢ₌₁ⁿ xᵢ") >= 0)
            check("code keeps its lines", texts(page).indexOf("    heat();   // a < b") >= 0)
            check("code in a sentence has the theme's colour", /<font color="#[0-9a-f]+">heat\(\)/.test(texts(page)))
            check("tables show their cells", texts(page).indexOf("Kitchen") >= 0)
            check("all widths are sane", blockViews(page).every(function(b) { return b.textWidth > 100 && b.height < 6000 }))
            kept.list = listOf(page)
            page.goTo(22)
        }],
        [function() { return blockViews(page).some(function(b) { return b.block.t === "fold" }) }, function() {
            function hidden(words) {
                return blockViews(page).filter(function(b) { return b.block.x === words && b.visible && b.height > 0 }).length === 0
            }
            check("folded sections start closed", hidden("Hidden at first") && hidden("Deeper"))
            page.toggleFold(1)
            check("and open", !hidden("Hidden at first") && !hidden("Deeper") && hidden("Hidden twice"))
            page.toggleFold(1)
            check("and close with all inside", hidden("Hidden at first") && hidden("Deeper"))
            page.goTo(25)
            check("going to a place inside opens it", page.openFolds[1] === true && page.openFolds[2] === true)
            page.goTo(10)
        }],
        [function() { return all(page, function(x) { return x.hasOwnProperty("sourceSize") && x.status === Image.Ready
                                                            && String(x.source).indexOf("one.png") > 0 }).length > 0 }, function() {
            check("pictures load", true)
            pages.push(Qt.resolvedUrl("pages/PicturePage.qml"),
                       { library: library, source: server + "/pictures/one.png", caption: "" }, PageStackAction.Immediate)
        }],
        [function() { return settled() && page.hasOwnProperty("zoom") && page.fitScale !== 1 }, function() {
            page.zoomTo(3, Qt.point(10, 10))
            check("a picture zooms, and swiping then moves it", page.zoom === 3 && !page.backNavigation)
            page.zoomTo(0.2, Qt.point(10, 10))
            check("and back", page.zoom === 1 && page.backNavigation)
            pop()
        }],
        [function() { return settled() && page.hasOwnProperty("article") }, function() {
            page.goTo(33)
        }],
        [function() { return texts(page).indexOf("The picture didn't load") >= 0 }, function() {
            check("a missing picture says so, with its description", texts(page).indexOf("A picture that is gone\n") >= 0)
            check("AI-written passages are labelled", page.article.blocks[28].x === "Written by an AI: Some Model")
            page.openContents()
        }],
        [function() { return settled() && page.hasOwnProperty("headings") && page.hasOwnProperty("topLevel") }, function() {
            check("the contents page lists the headings", texts(page).indexOf("Sums") >= 0)
            page.chosen(14)
            pop()
        }],
        [function() { return settled() && page.hasOwnProperty("article") }, function() {
            check("and goes to one", Math.abs(page.placeNow() - 14) <= 1)
            library.toggleSaved(page.post)
            page.keepPlace()
            library.openComments(page.post)
        }],
        // ---- Comments ----
        [function() { return settled() && page.hasOwnProperty("rows") && page.rows.length > 0 && commentRows(page).length > 5 }, function() {
            function order() { return page.rows.map(function(r) { return r.depth + (r.comment.author || "-") }).join(" ") }
            equal("threads, most liked first", order(), "0Ben 0Ann 1Writer 1 2Ann 0- 1Cat 0Dan")
            check("a comment's words are there", texts(page).indexOf("Most liked") >= 0)
            check("a deleted one holds its replies", texts(page).indexOf("This comment was deleted.") >= 0)
            check("Alignment Forum members are marked", texts(page).indexOf("Ben · 50 karma · ") >= 0 && texts(page).indexOf(" · AF") >= 0)
            check("a spoiler stays closed", texts(page).indexOf("secret") < 0)
            page.toggle(page.rows[1].comment.id)
            check("a thread folds away", texts(page).indexOf("A reply") < 0 && texts(page).indexOf("2 replies") >= 0)
            page.toggle(page.rows[1].comment.id)
            check("and comes back", texts(page).indexOf("A reply to the reply") >= 0)
            page.sortBy("new")
            equal("newest first", order(), "0Dan 0Ben 0Ann 1Writer 1 2Ann 0- 1Cat")
            page.sortBy("old")
            equal("oldest first", order(), "0- 1Cat 0Ann 1Writer 1 2Ann 0Ben 0Dan")
            library.follow("https://www.lesswrong.com/posts/abcdefghijklmnopq/x?commentId=commentdddddddddd")
        }],
        [function() { return settled() && page.focusId === "commentdddddddddd" && page.rows.length > 0 }, function() {
            check("a link to a comment opens its thread", page.post.id === "abcdefghijklmnopq")
            library.follow("https://www.alignmentforum.org/posts/lwxxxxxxxxxxxx009/empty")
        }],
        [function() { return settled() && page.article }, function() {
            equal("a link to a post opens it, with its real title", page.post.title, "Whole post 009")
            check("a post without text says so", texts(page).indexOf("This post has no text.") >= 0)
            library.openPost(library.kept("lwxxxxxxxxxxxx009") ? { id: "lwxxxxxxxxxxxx008", title: "Gone", page: "", time: 0,
                karma: 0, afKarma: 0, comments: 0, minutes: 0, link: "", af: false, curated: false, question: false,
                author: "", authorId: "", others: [], summary: "" } : null)
        }],
        [function() { return settled() && page.error }, function() {
            check("a post that isn't there says so", page.error.indexOf("isn't there") >= 0)
            pages.pop(pages.find(function(p) { return p.hasOwnProperty("currentTab") }), PageStackAction.Immediate)
        }],
        // ---- Search, an author, saved posts ----
        [function() { return settled() && page.hasOwnProperty("currentTab") }, function() {
            pages.push(Qt.resolvedUrl("pages/SearchPage.qml"), { library: library, forumKey: "lw" }, PageStackAction.Immediate)
        }],
        [function() { return settled() && page.hasOwnProperty("words") }, function() { page.search("  warm rooms ") }],
        [function() { return page.query.count > 0 && postRows(page).length > 0 }, function() {
            equal("search finds posts", page.query.at(0).title + page.query.count, "LW found 03")
            page.searchIn("af")
        }],
        [function() { return !page.query.loading }, function() {
            equal("in the other forum too", page.query.at(0).title, "AF found 0")
            page.search("nothing")
        }],
        [function() { return !page.query.loading }, function() {
            check("nothing found says so", page.query.count === 0 && texts(page).indexOf("No posts found") >= 0)
            library.openAuthor("writer7", "Writer & Co 7")
        }],
        [function() { return settled() && page.hasOwnProperty("authorId") && page.query.count > 0 }, function() {
            equal("a writer's posts", page.query.at(0).title, "LW by7 0")
            pages.push(Qt.resolvedUrl("pages/SavedPage.qml"), { library: library }, PageStackAction.Immediate)
        }],
        [function() { return settled() && page.hasOwnProperty("saved") && !page.hasOwnProperty("article") }, function() {
            equal("the saved post is listed", page.saved.map(function(s) { return s.post.title + s.whole }).join(), "Whole post 002true")
            library.toggleSaved(lw.at(5))
        }],
        [function() { return library.savedPosts().length === 2 && library.savedPosts()[0].whole }, function() {
            check("saving from the list fetches the text", true)
            library.toggleSaved(lw.at(5))
            equal("and can be undone", library.savedPosts().length, 1)
            pages.push(Qt.resolvedUrl("pages/SettingsPage.qml"), { library: library }, PageStackAction.Immediate)
        }],
        [function() { return settled() && page.hasOwnProperty("cleared") }, function() {
            library.setTextSize(2)
            library.setPreviews(false)
            pages.push(Qt.resolvedUrl("pages/AboutPage.qml"), { library: library }, PageStackAction.Immediate)
        }],
        [function() { return settled() && page.hasOwnProperty("openReposUrl") }, function() {
            check("the About page has its texts",
                  texts(page).indexOf("This app has been created using AI generated code (Claude code).") >= 0
                  && texts(page).indexOf("Made by Valatalo") >= 0
                  && page.openReposUrl === "https://openrepos.net/user/19764/programs")
            // ---- No connection ----
            library.server = "http://127.0.0.1:1"
            lw.refresh()
        }],
        [function() { return !lw.loading }, function() {
            check("no connection: says so and keeps the list", lw.error === "No connection to LessWrong." && lw.count === 25)
            library.openPost(library.savedPosts()[0].post)
        }],
        [function() { return settled() && page.article }, function() {
            check("the saved post opens offline", page.article.blocks.length === 37 && !page.loading)
        }],
        [function() { return page.placeNow() > 0 }, function() {
            check("where it was left", Math.abs(page.placeNow() - 14) <= 1)
            library.openPost(lw.at(7))
        }],
        [function() { return settled() && page.post.id === lw.at(7).id && page.error }, function() {
            check("an unread one can't, and says why", page.error === "No connection to LessWrong.")
            library.remember("smoke", "done")
            finish()
        }]
    ]
    readonly property var restarted: [
        [function() { return page && settled() && lw.count === 25 }, function() {
            equal("the last tab is remembered", page.currentTab, 1)
            equal("so is each tab's sort", lw.sortKey + "/" + lw.periodKey + " " + af.sortKey, "active/all hot")
            equal("and the settings", [library.textSize, library.previews, library.aiOnly].join(), "2,false,false")
            check("read posts are still marked", library.isRead(af.at(2).id) && !library.isRead(af.at(3).id))
            check("a read post's row has no opening lines", texts(page).indexOf("Opening") < 0)
            library.openPost(library.savedPosts()[0].post)
        }],
        [function() { return settled() && page.article && page.placeNow() > 0 }, function() {
            check("the saved post opens at its place", Math.abs(page.placeNow() - 14) <= 1)
            pop()
            library.clearDownloads()
            check("clearing keeps the saved post", library.savedPosts().length === 1 && library.savedPosts()[0].whole)
            check("and forgets what was read", !library.isRead(af.at(2).id))
            finish()
        }]
    ]
    readonly property var steps: secondRun ? restarted : firstRun

    Timer {
        id: ticker
        interval: 40
        repeat: true
        running: true
        triggeredOnStart: false
        onTriggered: {
            if (smoke.step === 0 && smoke.waited === 0) {
                smoke.secondRun = smoke.library.recall("smoke", "") === "done"
                smoke.library.browse = function(link) { smoke.opened = link }
            }
            if (smoke.step >= smoke.steps.length) return
            var current = smoke.steps[smoke.step], ready = false
            try { ready = !!current[0]() } catch (e) { if (smoke.waited > 240) console.log("SMOKE waiting: " + e) }
            if (!ready) {
                if (++smoke.waited > 250) { smoke.check("step " + smoke.step + " got ready in time", false); smoke.finish() }
                return
            }
            smoke.waited = 1
            smoke.step++
            try { current[1]() } catch (e2) { smoke.check("step " + (smoke.step - 1) + ": " + e2, false) }
        }
    }
}
