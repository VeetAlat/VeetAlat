import QtQuick 2.6
import "../js/forums.js" as Forums
import "../js/cache.js" as Cache

// One tab's posts: a forum, sorted one of its own ways. Every list is kept
// on the phone, so a tab opens at once, also offline.
PostQuery {
    id: store

    property string sortKey: "hot"
    property string periodKey: "week"
    readonly property var sort: Forums.sort(sortKey)
    readonly property var period: Forums.period(periodKey)
    readonly property bool aiOnly: forum.aiFilter && !!library && library.aiOnly
    readonly property string listKey: forumKey + "/" + sortKey + (sortKey === "top" ? "/" + periodKey : "")
                                      + (aiOnly ? "/ai" : "")
    // What the list is, in words.
    readonly property string about: sortKey === "top" ? sort.about + " " + period.about : sort.about

    property int maxAgeMs: 10 * 60 * 1000

    // The list was swapped for another one (not just refreshed).
    signal switched()

    makeRequest: function(offset) {
        return Forums.listRequest({ sort: sortKey, period: periodKey, aiOnly: aiOnly,
                                    offset: offset, now: Date.now() })
    }

    property bool _ready: false
    Component.onCompleted: {
        sortKey = Forums.sort(library.recall("sort/" + forumKey, "hot")).key
        periodKey = Forums.period(library.recall("period/" + forumKey, "week")).key
        _ready = true
        showKept()
    }
    onListKeyChanged: if (_ready) switchList()

    function select(key) {
        library.remember("sort/" + forumKey, key)
        if (sortKey === key) refreshIfStale()
        else sortKey = key
    }
    function selectPeriod(key) {
        library.remember("period/" + forumKey, key)
        periodKey = key
    }
    function switchList() {
        stop()
        error = ""
        showKept()
        switched()
        refreshIfStale()
    }
    function showKept() {
        var kept = null
        try { kept = Cache.list(listKey) } catch (e) { console.warn("lists: " + e) }
        fetched = kept ? kept.fetched : 0
        atEnd = false
        show(kept ? kept.items : [])
    }
    function refreshIfStale() {
        if (!loading && (count === 0 || Date.now() - fetched > maxAgeMs)) refresh()
    }
    onRefreshed: {
        try { Cache.saveList(listKey, fetched, items) } catch (e) { console.warn("lists: " + e) }
    }
}
