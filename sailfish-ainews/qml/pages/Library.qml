import QtQuick 2.6
import "../js/forums.js" as Forums
import "../js/cache.js" as Cache

// The app's one door to the forums and to what is kept on the phone:
// requests, posts and their comments, saved posts, read marks, settings.
Item {
    id: library
    visible: false

    property string server            // tests: a local server instead of the forums
    property var pages               // the app's page stack
    // Tests set this to see where a tap would go instead of opening the browser.
    property var browse: function(link) { Qt.openUrlExternally(link) }

    // ---- Settings ----
    readonly property var textSizes: [
        { name: "Small", scale: 0.88 }, { name: "Normal", scale: 1 },
        { name: "Large", scale: 1.2 }, { name: "Extra large", scale: 1.4 }
    ]
    property int textSize: 1
    readonly property real textScale: textSizes[textSize].scale
    property bool previews: true     // the opening lines under each headline
    property bool aiOnly: true       // LessWrong: only its posts about AI

    function setTextSize(index) { textSize = index; remember("textSize", index) }
    function setPreviews(on) { previews = on; remember("previews", on ? 1 : 0) }
    function setAiOnly(on) { aiOnly = on; remember("aiOnly", on ? 1 : 0) }
    function remember(key, value) {
        try { Cache.setSetting(key, value) } catch (e) { console.warn("settings: " + e) }
    }
    function recall(key, fallback) {
        try { return Cache.setting(key, fallback) } catch (e) { return fallback }
    }

    // ---- What was read and saved ----
    property var _opened: ({})
    property var _saved: ({})
    property int revision: 0         // goes up when either changes

    function isRead(id) { return _opened.hasOwnProperty(id) }
    function isSaved(id) { return _saved.hasOwnProperty(id) }

    Component.onCompleted: {
        textSize = Math.max(0, Math.min(textSizes.length - 1, Number(recall("textSize", 1)) || 0))
        previews = Number(recall("previews", 1)) === 1
        aiOnly = Number(recall("aiOnly", 1)) === 1
        reloadMarks()
    }
    function reloadMarks() {
        var opened = {}, saved = {}
        try {
            Cache.openedIds().forEach(function(id) { opened[id] = true })
            Cache.savedPosts().forEach(function(s) { saved[s.post.id] = true })
        } catch (e) { console.warn("library: " + e) }
        _opened = opened
        _saved = saved
        revision++
    }
    function markOpened(post) {
        _opened[post.id] = true
        revision++
        try { Cache.markOpened(post, Date.now()) } catch (e) { console.warn("library: " + e) }
    }
    function markUnread(id) {
        delete _opened[id]
        revision++
        try { Cache.markUnread(id) } catch (e) { console.warn("library: " + e) }
    }
    // Saving also fetches the post's text, so it can be read offline.
    function toggleSaved(post) {
        var on = !isSaved(post.id)
        if (on) _saved[post.id] = true
        else delete _saved[post.id]
        revision++
        try { Cache.setSaved(post, on ? Date.now() : 0) } catch (e) { console.warn("library: " + e) }
        if (on && !(kept(post.id) || {}).article) loadPost(post.id)
        return on
    }
    // { post, article, saved, place } as kept on the phone, or null
    function kept(id) {
        try { return Cache.post(id) } catch (e) { return null }
    }
    function savedPosts() {
        try { return Cache.savedPosts() } catch (e) { return [] }
    }
    function setPlace(id, place) {
        try { Cache.setPlace(id, place) } catch (e) { }
    }
    function clearDownloads() {
        try { Cache.clear() } catch (e) { console.warn("library: " + e) }
        pictureCache.clear()
        _threads = ({})
        _threadOrder = []
        reloadMarks()
    }

    // ---- Requests ----
    property int timeoutMs: 30000
    property var _requests: []

    // Posts a GraphQL body to a forum; done(status, text) follows, with
    // status 0 when there's no connection or no answer in time.
    function ask(forumKey, body, done) {
        var xhr = new XMLHttpRequest()
        var request = { xhr: xhr, deadline: Date.now() + timeoutMs, done: done }
        _requests.push(request)
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) library._finish(request, xhr.status, xhr.responseText)
        }
        xhr.open("POST", server !== "" ? server + "/" + forumKey : Forums.forum(forumKey).site + "/graphql")
        xhr.setRequestHeader("Content-Type", "application/json")
        xhr.send(body)
        watch.start()
        return request
    }
    function cancel(request) {
        if (!request) return
        request.done = null
        _finish(request, 0, "")
        request.xhr.abort()
    }
    function _finish(request, status, text) {
        var i = _requests.indexOf(request)
        if (i < 0) return
        _requests.splice(i, 1)
        if (_requests.length === 0) watch.stop()
        if (request.done) request.done(status, text)
    }
    Timer {
        id: watch
        interval: 1000
        repeat: true
        onTriggered: {
            var late = library._requests.filter(function(r) { return Date.now() > r.deadline })
            for (var i = 0; i < late.length; i++) {
                library._finish(late[i], 0, "")
                late[i].xhr.abort()
            }
        }
    }

    // ---- Posts and comments ----
    // Both come from LessWrong, whichever tab a post was found on: it has
    // every Alignment Forum post, with the whole discussion.
    signal postReady(string id, var post, var article)
    signal postFailed(string id, string message)
    signal commentsReady(string id, var comments)
    signal commentsFailed(string id, string message)

    property var _loading: ({})
    // The last few discussions, in memory only.
    property var _threads: ({})
    property var _threadOrder: []

    function loadPost(id) { _load("post", id, Forums.postRequest(id)) }
    function loadComments(id) { _load("comments", id, Forums.commentsRequest(id)) }
    function commentsOf(id) { return _threads.hasOwnProperty(id) ? _threads[id] : null }

    function _load(kind, id, body) {
        var key = kind + "/" + id
        if (_loading.hasOwnProperty(key)) return
        _loading[key] = true
        ask("lw", body, function(status, text) {
            var trouble = Forums.problem(status, "LessWrong")
            if (trouble !== "") {
                library._failed(kind, id, trouble)
                return
            }
            reader.sendMessage({ kind: kind, id: id, body: text, base: Forums.forum("lw").site })
        })
    }
    function _failed(kind, id, message) {
        delete _loading[kind + "/" + id]
        if (kind === "comments") commentsFailed(id, message)
        else postFailed(id, message)
    }
    WorkerScript {
        id: reader
        source: "../js/worker.js"
        onMessage: {
            var m = messageObject, id = m.id
            if (m.error) {
                library._failed(m.kind, id, "LessWrong's answer couldn't be read (" + m.error + ").")
                return
            }
            delete library._loading[m.kind + "/" + id]
            if (m.kind === "comments") {
                library._keepThread(id, m.comments)
                library.commentsReady(id, m.comments)
                return
            }
            var post = Forums.postFrom(m.post), before = library.kept(id)
            if (before) {
                post.summary = before.post.summary
                post.tab = before.post.tab
            }
            try { Cache.saveArticle(post, m.article) } catch (e) { console.warn("library: " + e) }
            library.postReady(id, post, m.article)
        }
    }
    function _keepThread(id, comments) {
        if (!_threads.hasOwnProperty(id)) _threadOrder.push(id)
        _threads[id] = comments
        while (_threadOrder.length > 5) delete _threads[_threadOrder.shift()]
    }

    // ---- Going places ----
    function openPost(post) {
        return pages.push(Qt.resolvedUrl("PostPage.qml"), { library: library, post: post })
    }
    function openComments(post, commentId) {
        return pages.push(Qt.resolvedUrl("CommentsPage.qml"),
                          { library: library, post: post, focusId: commentId || "" })
    }
    function openAuthor(id, name) {
        return pages.push(Qt.resolvedUrl("AuthorPage.qml"), { library: library, authorId: id, name: name })
    }
    // Links to the forums' own posts open here, the rest in the browser.
    function follow(link) {
        var ours = Forums.forumLink(link)
        if (!ours) { browse(link); return }
        var known = kept(ours.post)
        var post = known ? known.post : Forums.postFrom({ _id: ours.post, title: "Post" })
        if (ours.comment !== "") openComments(post, ours.comment)
        else openPost(post)
    }
}
