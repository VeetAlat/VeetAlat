// Comment threads: from the forum's flat list to the order they are read in.
// Plain ES5; parseComments needs html.js and latex.js loaded next to it.

// The forum's comments -> { id: comment }, each with its text as blocks.
function parseComments(results, options) {
    var comments = [], known = {}, i, c
    for (i = 0; i < results.length; i++) {
        var r = results[i]
        if (!r || !r._id) continue
        var parsed = r.deleted || !r.contents ? { blocks: [], notes: {} } : parseHtml(r.contents.html, options)
        c = {
            id: r._id,
            parent: r.parentCommentId || "",
            author: r.user ? r.user.displayName : "",
            authorId: r.user ? r.user._id : "",
            time: Date.parse(r.postedAt),
            karma: r.baseScore || 0,
            af: !!r.af,
            answer: !!r.answer,
            deleted: !!r.deleted,
            retracted: !!r.retracted,
            blocks: parsed.blocks,
            notes: parsed.notes
        }
        known[c.id] = c
        comments.push(c)
    }
    // An answer to a comment that isn't there starts its own thread.
    for (i = 0; i < comments.length; i++) {
        c = comments[i]
        if (c.parent !== "" && !known.hasOwnProperty(c.parent)) c.parent = ""
    }
    return comments
}

// Comments in reading order, each with how deep it is and how many replies
// it has under it. sort: "top" (karma), "new" or "old". Answers to a
// question come before ordinary comments, as on the site.
function orderThread(comments, sort) {
    var children = {}, i
    for (i = 0; i < comments.length; i++) {
        var p = comments[i].parent
        if (!children.hasOwnProperty(p)) children[p] = []
        children[p].push(comments[i])
    }
    function before(a, b) {
        if (a.answer !== b.answer) return a.answer ? -1 : 1
        if (sort === "new") return b.time - a.time
        if (sort === "old") return a.time - b.time
        return b.karma - a.karma || a.time - b.time
    }
    var out = [], visited = {}
    function walk(parent, depth, above) {
        var list = (children[parent] || []).slice().sort(before), total = 0
        for (var j = 0; j < list.length; j++) {
            var c = list[j]
            if (visited.hasOwnProperty(c.id)) continue
            visited[c.id] = true
            var row = { comment: c, depth: depth, above: above, replies: 0 }
            var at = out.length
            out.push(row)
            row.replies = walk(c.id, depth + 1, above.concat([c.id]))
            // A deleted comment only stays to hold the replies to it.
            if (c.deleted && row.replies === 0) { out.splice(at, 1); continue }
            total += 1 + row.replies
        }
        return total
    }
    walk("", 0, [])
    return out
}
