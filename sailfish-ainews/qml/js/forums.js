.pragma library

// The two forums, their own ways of sorting, and the questions the app asks
// them. Both run ForumMagnum and answer GraphQL at /graphql, open to
// anyone (https://www.lesswrong.com/api/SKILL.md).

var FORUMS = [
    { key: "lw", name: "LessWrong", site: "https://www.lesswrong.com", color: "#5f9b65",
      about: "Reasoning, science and AI", aiFilter: true },
    { key: "af", name: "AI Alignment Forum", shortName: "Alignment Forum",
      site: "https://www.alignmentforum.org", color: "#7d8fd6",
      about: "Research on making AI safe", aiFilter: false }
]

// view: the forum's own name for the sort.
var SORTS = [
    { key: "hot", name: "Hot", view: "magic", about: "New and upvoted, like the front page" },
    { key: "new", name: "New", view: "new", about: "Newest first" },
    { key: "top", name: "Top", view: "top", about: "Highest karma" },
    { key: "active", name: "Active", view: "recentComments", about: "Latest comments first" },
    { key: "curated", name: "Curated", view: "curated", about: "Picked by the moderators" }
]
var PERIODS = [
    { key: "week", name: "Week", days: 7, about: "of the past week" },
    { key: "month", name: "Month", days: 31, about: "of the past month" },
    { key: "year", name: "Year", days: 365, about: "of the past year" },
    { key: "all", name: "All time", days: 0, about: "of all time" }
]

// LessWrong's tag "AI", by which it can list only posts about AI.
var AI_TAG = "sYm3HiWcfZvrGu3ui"

var PAGE_SIZE = 25
var MAX_COMMENTS = 3000

function find(list, key) {
    for (var i = 0; i < list.length; i++) if (list[i].key === key) return list[i]
    return list[0]
}
function forum(key) { return find(FORUMS, key) }
function sort(key) { return find(SORTS, key) }
function period(key) { return find(PERIODS, key) }

var POST_FIELDS = "_id title pageUrl postedAt lastCommentedAt baseScore afBaseScore commentCount "
    + "readTimeMinutes url question af curatedDate user { _id displayName } coauthors { displayName }"
var LIST_FIELDS = POST_FIELDS + " contents { plaintextDescription }"

// Each of these gives the JSON body to post to /graphql.
function listRequest(options) {     // { sort, period, aiOnly, offset, now }
    var s = sort(options.sort)
    var input = { excludeEvents: true }
    if (s.key === "top") {
        var days = period(options.period).days
        if (days > 0) input.after = new Date(options.now - days * 86400000).toISOString().substr(0, 10)
    }
    if (options.aiOnly) input.filterSettings = { tags: [{ tagId: AI_TAG, filterMode: "Required" }] }
    var selector = {}
    selector[s.view] = input
    return postsRequest(selector, options.offset)
}
function authorRequest(userId, offset) {
    return postsRequest({ userPosts: { userId: userId, sortedBy: "new", excludeEvents: true } }, offset)
}
function postsRequest(selector, offset) {
    return JSON.stringify({
        query: "query($s: PostSelector, $n: Int, $o: Int) { posts(selector: $s, limit: $n, offset: $o) "
               + "{ results { " + LIST_FIELDS + " } } }",
        variables: { s: selector, n: PAGE_SIZE, o: offset || 0 }
    })
}
function searchRequest(words, offset) {
    return JSON.stringify({
        query: "query($q: String!, $n: Int, $o: Int) { search(query: $q, types: [posts], limit: $n, offset: $o) "
               + "{ results { post { " + LIST_FIELDS + " } } } }",
        variables: { q: words, n: PAGE_SIZE, o: offset || 0 }
    })
}
function postRequest(id) {
    return JSON.stringify({
        query: "query($id: String) { post(selector: { _id: $id }) { result { " + POST_FIELDS
               + " contents { html } } } }",
        variables: { id: id }
    })
}
function commentsRequest(postId) {
    return JSON.stringify({
        query: "query($id: String, $n: Int) { comments(selector: { postCommentsTop: { postId: $id } }, limit: $n) "
               + "{ results { _id parentCommentId postedAt baseScore af answer deleted retracted "
               + "user { _id displayName } contents { html } } } }",
        variables: { id: postId, n: MAX_COMMENTS }
    })
}

// A few lines of a post's opening, tidied for the list.
function summaryOf(text) {
    var s = String(text || "").replace(/^\s*(?:[>#*\-]+\s+)+/gm, "").replace(/\[\d+\]/g, "")
        .replace(/\s+/g, " ").replace(/^ | $/g, "")
    if (s.length <= 240) return s
    return s.substr(0, 240).replace(/\s+\S*$/, "") + "…"
}

// What the app keeps of a post, from what the forum tells.
function postFrom(r) {
    var others = [], i
    for (i = 0; r.coauthors && i < r.coauthors.length; i++) {
        if (r.coauthors[i]) others.push(r.coauthors[i].displayName)
    }
    return {
        id: r._id,
        title: r.title || "(no title)",
        page: r.pageUrl || "https://www.lesswrong.com/posts/" + r._id,
        time: Date.parse(r.postedAt) || 0,
        lastComment: Date.parse(r.lastCommentedAt) || 0,
        karma: r.baseScore || 0,
        afKarma: r.afBaseScore || 0,
        comments: r.commentCount || 0,
        minutes: r.readTimeMinutes || 0,
        link: /^https?:\/\//.test(r.url || "") ? r.url : "",
        question: !!r.question,
        af: !!r.af,
        curated: !!r.curatedDate,
        author: r.user ? r.user.displayName : "",
        authorId: r.user ? r.user._id : "",
        others: others,
        summary: summaryOf(r.contents ? r.contents.plaintextDescription : "")
    }
}

// The posts in the forum's answer to a list or search. Throws when the
// answer has none, with the forum's own reason.
function postsFrom(body) {
    var answer = JSON.parse(body), out = [], i
    var found = answer.data ? answer.data.posts || answer.data.search : null
    if (!found) throw new Error(answer.errors && answer.errors[0] ? answer.errors[0].message : "no posts")
    for (i = 0; i < found.results.length; i++) {
        var r = found.results[i]
        if (r && r.post !== undefined) r = r.post
        if (r && r._id) out.push(postFrom(r))
    }
    return out
}

// Why a request failed, in words. "" when it didn't.
function problem(status, name) {
    if (status === 200) return ""
    if (status === 0) return "No connection to " + name + "."
    if (status === 429) return name + " asks for a short break (too many requests). Try again in a few minutes."
    if (status >= 500) return name + " has trouble right now (error " + status + ")."
    return name + " answered with error " + status + "."
}

// Links to posts and comments on the forums open in the app.
// { post: id, comment: id or "" }, or null for any other link.
function forumLink(url) {
    var m = /^https?:\/\/(?:www\.)?(?:lesswrong\.com|alignmentforum\.org|lesserwrong\.com|greaterwrong\.com)\/(?:posts|s\/[A-Za-z0-9]+\/p|events)\/([A-Za-z0-9]{15,24})(?=[\/?#]|$)(.*)$/.exec(url)
    if (!m) return null
    var c = /(?:commentId=|comment\/|#comment-|#)([A-Za-z0-9]{17})(?![A-Za-z0-9])/.exec(m[2])
    return { post: m[1], comment: c ? c[1] : "" }
}
