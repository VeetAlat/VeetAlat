import QtQuick 2.6
import "../js/forums.js" as Forums

// A list of posts from a forum, fetched a page at a time.
QtObject {
    id: query

    property var library
    property string forumKey: "lw"
    readonly property var forum: Forums.forum(forumKey)

    // The request for the posts from this offset on; "" for none. Set by
    // whoever uses the query.
    property var makeRequest: function(offset) { return "" }

    // id -> post, for every post seen. Never swapped for a new object: rows
    // on their way out would lose their post under them.
    readonly property var posts: ({})
    property ListModel model: ListModel { }  // the ids in order, as { postId }
    readonly property int count: model.count
    property bool loading: false             // the first page
    property bool loadingMore: false
    property bool atEnd: false
    property string error: ""
    property real fetched: 0                 // when the first page came (ms)

    signal refreshed(var items)

    property int _offset: 0
    property var _listed: ({})
    property var _request: null

    function show(items) {
        model.clear()
        _listed = ({})
        _offset = 0
        append(items)
    }
    // Lists shift between pages when new posts come, so repeats are left out.
    function append(items) {
        for (var i = 0; i < items.length; i++) {
            if (_listed.hasOwnProperty(items[i].id)) continue
            _listed[items[i].id] = true
            items[i].tab = forumKey
            posts[items[i].id] = items[i]
            model.append({ postId: items[i].id })
        }
        _offset += items.length
    }
    function at(index) {
        return index >= 0 && index < model.count ? posts[model.get(index).postId] : null
    }

    function stop() {
        library.cancel(_request)
        _request = null
        loading = false
        loadingMore = false
    }
    function refresh() {
        stop()
        var body = makeRequest(0)
        if (body === "") return
        loading = true
        _request = library.ask(forumKey, body, function(status, text) {
            query._request = null
            query.loading = false
            var items = query._read(status, text)
            if (!items) return
            query.fetched = Date.now()
            query.atEnd = items.length === 0
            query.show(items)
            query.refreshed(items)
        })
    }
    function loadMore() {
        if (loading || loadingMore || atEnd || count === 0) return
        var body = makeRequest(_offset)
        if (body === "") return
        loadingMore = true
        _request = library.ask(forumKey, body, function(status, text) {
            query._request = null
            query.loadingMore = false
            var items = query._read(status, text)
            if (!items) return
            query.atEnd = items.length === 0
            query.append(items)
        })
    }
    function _read(status, text) {
        error = Forums.problem(status, forum.name)
        if (error !== "") return null
        try {
            return Forums.postsFrom(text)
        } catch (e) {
            error = forum.name + "'s answer couldn't be read (" + (e.message || e) + ")."
            return null
        }
    }
}
