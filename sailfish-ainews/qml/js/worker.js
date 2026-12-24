// Reads posts and comments off the screen's thread: a long post takes a
// moment to pick apart, and this way scrolling never stutters while it does.
Qt.include("latex.js")
Qt.include("html.js")
Qt.include("threads.js")

WorkerScript.onMessage = function(message) {
    var reply = { id: message.id, kind: message.kind }
    try {
        var data = JSON.parse(message.body)
        if (!data.data) throw new Error(data.errors && data.errors[0] ? data.errors[0].message : "no data")
        if (message.kind === "comments") {
            reply.comments = parseComments(data.data.comments.results, { base: message.base })
        } else {
            var post = data.data.post ? data.data.post.result : null
            if (!post) throw new Error("the post isn't there")
            var html = post.contents ? post.contents.html : ""
            delete post.contents
            reply.post = post
            reply.article = parseHtml(html, { base: message.base })
        }
    } catch (e) {
        reply.error = String(e.message || e)
    }
    WorkerScript.sendMessage(reply)
}
