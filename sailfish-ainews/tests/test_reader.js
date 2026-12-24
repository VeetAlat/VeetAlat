// Tests of the app's plain JavaScript: node tests/test_reader.js
"use strict"
const fs = require("fs"), path = require("path"), vm = require("vm")
const assert = require("assert").strict

function load(...files) {
    const context = vm.createContext({})
    for (const f of files) {
        const code = fs.readFileSync(path.join(__dirname, "../qml/js", f), "utf8")
        vm.runInContext(code.replace(/^\.pragma library$/m, ""), context, { filename: f })
    }
    return context
}
// Objects from the other context, as ordinary ones.
const own = x => JSON.parse(JSON.stringify(x))
const fixture = f => fs.readFileSync(path.join(__dirname, "fixtures", f), "utf8")

let passed = 0, failed = 0
function test(name, body) {
    try { body(); passed++ } catch (e) { failed++; console.log("FAIL " + name + "\n" + e.message + "\n") }
}
const reader = load("latex.js", "html.js", "threads.js")
const blocks = html => own(reader.parseHtml(html, { base: "https://www.lesswrong.com" }).blocks)
const texts = html => blocks(html).map(b => b.x)

// ---- Posts ----
const post = own(reader.parseHtml(fixture("post.html"), { base: "https://www.lesswrong.com" }))
const has = part => post.blocks.find(b => Object.keys(part).every(k => JSON.stringify(b[k]) === JSON.stringify(part[k])))

test("the fixture is read whole", () => assert.equal(post.blocks.length, 37))
test("headings keep their level and address", () => {
    assert.ok(has({ t: "h", x: "What a thermostat wants", l: 1, id: "Start" }))
    assert.ok(has({ t: "h", x: "Sums", l: 2, id: "Sums" }))
})
test("bold, italics and links; relative links made whole; & kept in addresses", () =>
    assert.equal(post.blocks[1].x, 'A thermostat <b>keeps</b> a room <i>warm &amp; dry</i>, or so the '
        + '<a href="https://example.org/a?b=1&c=2">story</a> goes.<a href="#fnaa1">[1]</a> See '
        + '<a href="https://www.lesswrong.com/posts/abcdefghijklmnopq/another-post">another post</a> '
        + 'and <a href="#Sums">the sums</a>.'))
test("scripts and styles are left out", () =>
    assert.ok(!JSON.stringify(post).match(/never shown|color: red/)))
test("lists: bullets, numbers from start and value, depth, second paragraphs", () => {
    assert.ok(has({ x: "First", m: "•", ind: 1 }))
    assert.ok(has({ x: "Inside", m: "•", ind: 2 }))
    assert.ok(has({ x: "Three", m: "3." }))
    assert.ok(has({ x: "Seven", m: "7." }))
    assert.equal(has({ x: "still second", ind: 1 }).m, undefined)
})
test("quotes, also inside quotes", () => {
    assert.ok(has({ x: "Quoted", q: 1 }))
    assert.ok(has({ x: "Quoted twice", q: 2 }))
})
test("pictures with captions; one in a sentence splits it", () => {
    assert.ok(has({ t: "img", src: "https://pictures.example/one.png", cap: "Figure 1: <i>warmth</i>" }))
    assert.deepEqual(post.blocks.slice(11, 14).map(b => b.x || b.src),
                     ["Before", "https://pictures.invalid/protocol.png", "after"])
})
test("formulas, both ways the forums write them", () => {
    assert.ok(has({ x: "Energy is E = mc², about 2 · 10²⁵ in all." }))
    assert.ok(has({ t: "math", x: "(a+b)/c ≤ ∑ᵢ₌₁ⁿ xᵢ" }))
})
test("raised and lowered text", () => assert.ok(has({ x: "Water is H₂O and that is x¹⁰." })))
test("code keeps its lines and signs", () =>
    assert.ok(has({ t: "code", x: "if (cold) {\n    heat();   // a < b\n}" })))
test("tables", () => {
    const t = has({ t: "table" })
    assert.deepEqual(t.rows.map(r => r.length), [2, 2, 2])
    assert.equal(t.head, true)
    assert.equal(t.cap, "Table 1")
})
test("folds and spoilers hold what is in them", () => {
    assert.ok(has({ t: "fold", x: "<b>More</b> on this", n: 1 }))
    assert.ok(has({ x: "Hidden twice", f: [1, 2] }))
    assert.ok(has({ x: "The butler did it", f: [3] }))
    assert.equal(has({ x: "The end." }).f, undefined)
})
test("AI-written parts are marked", () => assert.ok(has({ t: "label", x: "Written by an AI: Some Model" })))
test("videos become links, widgets a note", () => {
    assert.ok(has({ t: "embed", src: "https://www.youtube.com/watch?v=abc_123" }))
    assert.ok(has({ t: "embed", src: "" }))
})
test("crossed tags are put right, and script links dropped", () =>
    assert.ok(has({ x: "Bold <b>across <i>two</i></b><i> kinds</i> of tag, 1 &lt; 2, and a bad link." })))
test("footnotes, at the end and by address", () => {
    assert.equal(post.notes.fnaa1, "It <i>is</i> a story.<br><br>With two paragraphs.")
    assert.equal(post.blocks[36].t, "note")
})
test("broken or empty markup doesn't stop the reader", () => {
    assert.deepEqual(blocks(""), [])
    assert.deepEqual(blocks("<p></p><p>&nbsp;</p>"), [])
    assert.deepEqual(texts("no tags"), ["no tags"])
    assert.deepEqual(texts("<p>a<b>b"), ["a<b>b</b>"])
    assert.deepEqual(texts("</b></div></li></ul><p>x</p>"), ["x"])
    assert.deepEqual(texts("<p>a <</p>"), ["a &lt;"])
})
test("markup in the text stays text", () =>
    assert.deepEqual(texts("<p>&lt;img src=x&gt; &amp;amp;</p>"), ["&lt;img src=x&gt; &amp;amp;"]))
test("a long post is quick", () => {
    const start = Date.now()
    assert.equal(blocks("<p>Some <b>words</b> here.</p>".repeat(20000)).length, 20000)
    assert.ok(Date.now() - start < 3000)
})

// ---- Formulas ----
for (const [latex, text] of [
    ["x^2", "x²"], ["x_{ij}", "xᵢⱼ"], ["\\alpha\\beta", "αβ"], ["\\frac{1}{2}", "1/2"],
    ["\\sqrt{x+1}", "√(x+1)"], ["\\mathbb{R}^n", "ℝⁿ"], ["a \\to b", "a → b"],
    ["\\text{if } x", "if x"], ["\\left( a \\right)", "( a )"], ["10\\%", "10%"], ["", ""]
]) test("formula " + latex, () =>
    assert.equal(reader.latexToText(latex).replace(/\s+/g, ""), text.replace(/\s+/g, "")))
test("unfinished formulas don't stop it", () => {
    for (const s of ["\\frac{", "{", "}", "x^", "\\", "\\begin{matrix} a & b", "\\left(", "x_{"])
        assert.equal(typeof reader.latexToText(s), "string")
})

// ---- Comments ----
const comments = reader.parseComments(JSON.parse(fixture("comments.json")), { base: "https://www.lesswrong.com" })
const order = sort => own(reader.orderThread(comments, sort)).map(r => r.depth + (r.comment.author || "-"))
test("threads by karma, new and old", () => {
    assert.deepEqual(order("top"), ["0Ben", "0Ann", "1Writer 1", "2Ann", "0-", "1Cat", "0Dan"])
    const time = r => r.comment.time
    for (const [sort, sign] of [["new", -1], ["old", 1]]) {
        const top = own(reader.orderThread(comments, sort)).filter(r => r.depth === 0)
        for (let i = 1; i < top.length; i++) assert.ok(sign * (time(top[i]) - time(top[i - 1])) >= 0)
    }
})
test("rows know their replies and what they are under", () => {
    const rows = own(reader.orderThread(comments, "top"))
    assert.equal(rows[1].replies, 2)
    assert.deepEqual(rows[3].above, [rows[1].comment.id, rows[2].comment.id])
})
test("comments answering each other in a circle don't hang it", () => {
    const c = (id, parent) => ({ id, parent, karma: 0, time: 0, answer: false, deleted: false })
    assert.equal(reader.orderThread([c("a", "b"), c("b", "a"), c("c", "")], "top").length, 1)
})

// ---- The forums ----
const forums = load("forums.js")
const ask = options => JSON.parse(forums.listRequest(options)).variables
const now = Date.parse("2026-12-24T12:00:00Z")
test("each sort asks for the forum's own view", () => {
    for (const [sort, view] of [["hot", "magic"], ["new", "new"], ["top", "top"],
                                ["active", "recentComments"], ["curated", "curated"]])
        assert.deepEqual(Object.keys(ask({ sort, period: "all", now }).s), [view])
})
test("Top has a start date, but not of all time", () => {
    assert.equal(ask({ sort: "top", period: "week", now }).s.top.after, "2026-12-17")
    assert.equal(ask({ sort: "top", period: "all", now }).s.top.after, undefined)
})
test("only AI, and later pages", () => {
    assert.equal(ask({ sort: "new", aiOnly: true, now }).s.new.filterSettings.tags.length, 1)
    assert.equal(ask({ sort: "new", now }).s.new.filterSettings, undefined)
    assert.equal(ask({ sort: "new", offset: 50, now }).o, 50)
})
test("posts from a list and from a search, with holes in them", () => {
    const r = { _id: "x", title: null, user: null, coauthors: [null, { displayName: "B" }] }
    const list = own(forums.postsFrom(JSON.stringify({ data: { posts: { results: [null, r] } } })))
    assert.equal(list.length, 1)
    assert.deepEqual([list[0].title, list[0].author, list[0].others], ["(no title)", "", ["B"]])
    assert.equal(forums.postsFrom(JSON.stringify({ data: { search: { results: [{ post: r }, { post: null }] } } })).length, 1)
})
test("the forum's own reason when it refuses", () =>
    assert.throws(() => forums.postsFrom('{"errors":[{"message":"no such view"}],"data":null}'), /no such view/))
test("reasons in words", () => {
    assert.equal(forums.problem(200, "X"), "")
    assert.match(forums.problem(0, "X"), /No connection to X/)
    assert.match(forums.problem(429, "X"), /few minutes/)
    assert.match(forums.problem(503, "X"), /503/)
})
test("links to posts and comments open in the app, others don't", () => {
    const id = "abcdefghijklmnopq", comment = "qponmlkjihgfedcba"
    const link = url => own(forums.forumLink(url))
    assert.deepEqual(link(`https://www.lesswrong.com/posts/${id}/a-post`), { post: id, comment: "" })
    assert.deepEqual(link(`https://www.alignmentforum.org/posts/${id}/x?commentId=${comment}`), { post: id, comment })
    assert.deepEqual(link(`https://lesswrong.com/s/abc123/p/${id}#${comment}`), { post: id, comment })
    for (const url of ["https://www.lesswrong.com/users/someone", "https://www.lesswrong.com/",
                       `https://example.org/posts/${id}/x`, `https://evil.example/?https://www.lesswrong.com/posts/${id}`])
        assert.equal(link(url), null)
})

// ---- Small texts ----
const text = load("text.js")
test("times", () => {
    const ago = ms => text.relativeTime(now - ms, now), hour = 3600000
    assert.deepEqual([ago(5000), ago(5 * 60000), ago(3 * hour), ago(30 * hour), ago(72 * hour)],
                     ["just now", "5 min ago", "3 h ago", "yesterday", "3 days ago"])
    assert.match(ago(400 * 24 * hour), /^\d+\.\d+\.2025$/)
    assert.equal(text.relativeTime(0, now), "")
})
test("numbers and names", () => {
    assert.equal(text.karma(-3), "−3")
    assert.equal(text.count(1, "comment", "comments"), "1 comment")
    assert.deepEqual([text.readingTime(0), text.readingTime(9), text.readingTime(60), text.readingTime(76)],
                     ["", "9 min read", "1 h read", "1 h 16 min read"])
    assert.equal(text.authors({ author: "A", others: ["B", "C", "D"] }), "A, B and 2 others")
    assert.equal(text.authors({ author: "", others: [] }), "Unknown")
    assert.equal(text.host("https://www.example.org/a"), "example.org")
})

// The phone's Qt 5.6 only knows the JavaScript of 2009.
test("no newer JavaScript in the app", () => {
    const dir = path.join(__dirname, "../qml")
    for (const f of fs.readdirSync(dir, { recursive: true })) {
        if (!/\.(js|qml)$/.test(f)) continue
        const code = fs.readFileSync(path.join(dir, f), "utf8")
            .replace(/"(?:[^"\\\n]|\\.)*"/g, '""').replace(/\/\/.*$/gm, "")
        const found = /^\s*(?:let|const|class)\s|=>|`|\.(?:includes|startsWith|endsWith|padStart|repeat)\(/m.exec(code)
        assert.equal(found && found[0], null, f)
    }
})

console.log(`passed: ${passed}, failed: ${failed}`)
process.exit(failed ? 1 : 0)
