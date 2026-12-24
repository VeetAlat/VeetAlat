// Turns a post's or comment's HTML into a list of blocks the app can draw:
// paragraphs, headings, list items, quotes, pictures, tables, code, maths,
// foldable sections and footnotes. Text keeps its bold, italics and links
// as the small markup QML's Text.StyledText understands.
//
// A block is { t: type, x: text } plus, when they apply:
//   q     how many quotes it is inside        ind   how deep in lists
//   m     list marker ("•", "3.")             f     the folded sections it is in
//   l, id a heading's level and anchor        src, cap   a picture and its caption
//   rows, w  a table's cells and column widths
// Plain ES5 with no imports; needs latex.js loaded next to it.

// Stands for "the colour of code": swapped for the theme's when drawn.
var CODE_COLOR = "\uE000"

var ENTITIES = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: "\u00a0", ndash: "–",
    mdash: "—", lsquo: "‘", rsquo: "’", ldquo: "“", rdquo: "”", hellip: "…", bull: "•", middot: "·",
    copy: "©", reg: "®", trade: "™", deg: "°", plusmn: "±", times: "×", divide: "÷", laquo: "«",
    raquo: "»", euro: "€", pound: "£", sect: "§", para: "¶", rarr: "→", larr: "←", harr: "↔",
    uarr: "↑", darr: "↓", rArr: "⇒", hArr: "⇔", minus: "−", le: "≤", ge: "≥", ne: "≠", asymp: "≈",
    infin: "∞", sum: "∑", radic: "√", alpha: "α", beta: "β", gamma: "γ", delta: "δ",
    epsilon: "ε", theta: "θ", lambda: "λ", mu: "μ", pi: "π", sigma: "σ", tau: "τ", phi: "φ",
    omega: "ω", Delta: "Δ", Sigma: "Σ", Omega: "Ω", auml: "ä", ouml: "ö", uuml: "ü", Auml: "Ä",
    Ouml: "Ö", Uuml: "Ü", aring: "å", Aring: "Å", eacute: "é", egrave: "è", agrave: "à",
    ccedil: "ç", ntilde: "ñ", oslash: "ø", aelig: "æ", szlig: "ß", dagger: "†", Dagger: "‡",
    frac12: "½", frac14: "¼", frac34: "¾", sup2: "²", sup3: "³", prime: "′", Prime: "″",
    ensp: " ", emsp: " ", thinsp: " ", zwj: "\u200d", zwnj: "\u200c", shy: "" }

function decodeEntities(s) {
    if (s.indexOf("&") < 0) return s
    return s.replace(/&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]*);/g, function(all, e) {
        if (e.charAt(0) === "#") {
            var n = /^#x/i.test(e) ? parseInt(e.substr(2), 16) : parseInt(e.substr(1), 10)
            if (!(n > 0 && n <= 0x10ffff)) return ""
            return n > 0xffff ? String.fromCharCode(0xd800 + ((n - 0x10000) >> 10),
                                                    0xdc00 + ((n - 0x10000) & 0x3ff))
                              : String.fromCharCode(n)
        }
        return ENTITIES.hasOwnProperty(e) ? ENTITIES[e] : all
    })
}
function escapeText(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}
// StyledText takes an address as it is, "&" and all.
function hrefText(url) {
    return url.replace(/"/g, "%22").replace(/</g, "%3C").replace(/>/g, "%3E").replace(/\s/g, "%20")
}
// The words of styled text, without its markup.
function plainOf(styled) {
    return decodeEntities(styled.replace(/<br>/g, "\n").replace(/<[^>]*>/g, ""))
}

function attribute(tag, name) {
    var m = new RegExp("\\s" + name + "\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s>]+))", "i").exec(tag)
    return m ? decodeEntities(m[1] !== undefined ? m[1] : m[2] !== undefined ? m[2] : m[3]) : ""
}
function hasClass(tag, name) {
    return (" " + attribute(tag, "class") + " ").indexOf(" " + name + " ") >= 0
}

// A link's full address. Links within the page stay as "#anchor".
function fullUrl(url, base) {
    url = url.replace(/^\s+|\s+$/g, "")
    if (url === "") return ""
    if (/^\/\//.test(url)) return "https:" + url
    if (url.charAt(0) === "/") return base + url
    if (/^(https?|mailto|data):/i.test(url) || url.charAt(0) === "#") return url
    if (/^[a-z][a-z0-9+.\-]*:/i.test(url)) return ""          // javascript: and such
    return /^[\w\-]+(\.[\w\-]+)+(\/|$)/.test(url) ? "https://" + url : base + "/" + url
}

var INLINE_TAGS = { b: "b", strong: "b", i: "i", em: "i", cite: "i", "var": "i", dfn: "i", u: "u",
    ins: "u", s: "s", del: "s", strike: "s" }
var BLOCK_TAGS = { p: 1, div: 1, section: 1, article: 1, header: 1, footer: 1, main: 1, aside: 1,
    figure: 1, address: 1, center: 1, dl: 1, dt: 1, dd: 1, form: 1, fieldset: 1 }
var SKIPPED_TAGS = { script: 1, style: 1, svg: 1, noscript: 1, template: 1, head: 1, title: 1,
    button: 1, select: 1, textarea: 1, object: 1, "mjx-assistive-mml": 1 }

// options.base: the site's address, for links without one.
// Returns { blocks: [...], notes: { anchor: styled text } }.
function parseHtml(html, options) {
    var base = options && options.base ? options.base : "https://www.lesswrong.com"
    html = String(html || "")
    var pos = 0, len = html.length

    var blocks = [], notes = {}, noteOrder = []
    var text = ""            // the block being written
    var open = []            // its open inline tags: [{ tag, close }]
    var type = "p", level = 0, anchor = ""
    var quotes = 0, lists = [], marker = ""
    var folds = [], foldCount = 0, awaitingSummary = false
    var summary = null       // the title of a <details> being read: its pieces
    var boxes = []           // open <div>s and such; { fold } closes that fold
    var caption = null       // set inside a <figcaption>: the block it belongs to
    var lastPicture = null
    var table = null, tableDepth = 0
    var note = null          // the footnote being written: { id, parts }
    var raised = []          // where each open <sup>/<sub> began

    function put(s) { text += s }
    function trimmed(s) {
        return s.replace(/^(?:\s|<br>)+/, "").replace(/(?:\s|<br>)+$/, "")
    }
    function isEmpty(s) {
        return s.replace(/<[^>]*>/g, "").replace(/[\s\u00a0\u200b\ufeff]+/g, "") === ""
    }
    function reopen() {
        text = ""
        for (var i = 0; i < open.length; i++) text += open[i].tag
        for (i = 0; i < raised.length; i++) raised[i].at = text.length
    }
    function add(block) {
        if (quotes > 0) block.q = quotes
        if (lists.length > 0) block.ind = lists.length
        if (folds.length > 0) block.f = folds.slice()
        if (marker !== "" && block.t !== "hr") {
            block.m = marker
            marker = ""
        }
        if (block.t === "img" || block.t === "table") lastPicture = block
        blocks.push(block)
        return block
    }
    // Ends the block being written.
    function flush() {
        var s = text
        for (var i = open.length - 1; i >= 0; i--) s += open[i].close
        reopen()
        var kind = type, lvl = level, id = anchor
        if (isEmpty(s)) return
        s = trimmed(s)
        if (summary) { summary.push(s); return }
        if (note) { note.parts.push(s); return }
        if (table) { table.cell = table.cell ? table.cell + "<br>" + s : s; return }
        if (caption) {
            var where = caption.block || lastPicture
            if (where) where.cap = where.cap ? where.cap + "<br>" + s : s
            else add({ t: "p", x: "<i>" + s + "</i>" })
            return
        }
        // A paragraph that is one formula gets a line of its own.
        var math = /^\uE001([\s\S]*)\uE002([.,;:]?)$/.exec(s.replace(/<\/?[biu]>/g, ""))
        if (math && math[1].indexOf("\uE001") < 0) {
            add({ t: "math", x: decodeEntities(math[1].replace(/<br>/g, "\n")) + math[2] })
            return
        }
        var block = add({ t: kind, x: s.replace(/[\uE001\uE002]/g, "") })
        if (kind === "h") {
            block.l = lvl
            if (id) block.id = id
        }
    }
    function openInline(tag, close) {
        open.push({ tag: tag, close: close })
        put(tag)
    }
    function closeInline(close) {
        for (var i = open.length - 1; i >= 0; i--) {
            if (open[i].close !== close) continue
            // Tags opened later are closed and opened again around it.
            for (var j = open.length - 1; j >= i; j--) put(open[j].close)
            open.splice(i, 1)
            for (j = i; j < open.length; j++) put(open[j].tag)
            return
        }
    }
    // A title to tap; what follows is inside until the fold's element ends.
    function startFold(title) {
        awaitingSummary = false
        add({ t: "fold", x: title.replace(/[\uE001\uE002]/g, ""), n: ++foldCount })
        folds.push(foldCount)
    }
    // Skips the element whose opening tag was just read.
    function skipElement(name) {
        var re = new RegExp("<(/?)" + name + "(?=[\\s>/])[^>]*>", "gi"), depth = 1, m
        re.lastIndex = pos
        while ((m = re.exec(html)) !== null) {
            if (m[1]) depth--
            else if (!/\/>$/.test(m[0])) depth++
            if (depth === 0) { pos = re.lastIndex; return }
        }
        pos = len
    }
    function innerHtml(name) {
        var start = pos
        skipElement(name)
        var end = html.lastIndexOf("</", pos - 1)
        return html.substring(start, end >= start ? end : pos)
    }
    function addFormula(source, name, block) {
        var shown = escapeText(latexToText(source))
        skipElement(name)
        if (shown === "") return
        // Marked, so that a formula alone in its paragraph can be told.
        shown = "\uE001" + shown.replace(/\n/g, "<br>") + "\uE002"
        if (block && !table && !note) { flush(); put(shown); flush() }
        else put(shown)
    }
    function addPicture(tag) {
        var src = fullUrl(attribute(tag, "src") || attribute(tag, "data-src"), base)
        if (src === "" || summary) return
        flush()
        var keepMarker = marker
        var picture = { t: "img", src: src }
        var alt = attribute(tag, "alt")
        if (alt !== "" && !/^(image|img|.*\.(png|jpe?g|gif|webp|svg))$/i.test(alt)) picture.alt = alt
        if (table) { table.pictures.push(picture); return }
        if (note) return
        add(picture)
        if (keepMarker === "") return
        delete picture.m
        marker = keepMarker
    }
    function addEmbed(src, label) {
        flush()
        if (table || note) return
        var host = /^https?:\/\/(?:www\.)?([^\/?#]+)/i.exec(src)
        var video = /(?:youtube(?:-nocookie)?\.com\/embed\/|youtu\.be\/)([\w\-]+)/.exec(src)
        add({ t: "embed", src: video ? "https://www.youtube.com/watch?v=" + video[1] : src,
              x: label || (video ? "Video on YouTube" : host ? "Embedded page from " + host[1] : "Embedded page") })
    }
    function endRow() {
        endCell()
        if (table.row && table.row.some(function(c) { return !isEmpty(c) })) table.rows.push(table.row)
        table.row = null
    }
    function endCell() {
        if (!table || table.cell === null) return
        flush()
        if (!table.row) table.row = []
        table.row.push(table.cell.replace(/[\uE001\uE002]/g, ""))
        for (var i = 1; i < table.span; i++) table.row.push("")
        table.cell = null
    }
    function endTable() {
        endRow()
        var done = table
        table = null
        if (done.rows.length > 0) {
            var columns = 0, i, j
            for (i = 0; i < done.rows.length; i++) columns = Math.max(columns, done.rows[i].length)
            if (columns === 1) {
                for (i = 0; i < done.rows.length; i++) add({ t: "p", x: done.rows[i][0] })
            } else {
                // Widths in letters: room for the longest word, up to a readable line.
                var widths = []
                for (j = 0; j < columns; j++) {
                    var longest = 0, word = 0
                    for (i = 0; i < done.rows.length; i++) {
                        while (done.rows[i].length < columns) done.rows[i].push("")
                        var plain = plainOf(done.rows[i][j])
                        longest = Math.max(longest, plain.length)
                        plain.split(/\s+/).forEach(function(w) { word = Math.max(word, w.length) })
                    }
                    widths.push(Math.max(4, Math.min(26, Math.max(longest, word))))
                }
                add({ t: "table", rows: done.rows, w: widths, head: done.head })
            }
        }
        for (var k = 0; k < done.pictures.length; k++) add(done.pictures[k])
    }

    function openTag(name, tag) {
        if (SKIPPED_TAGS.hasOwnProperty(name)) { skipElement(name); return }
        if (name === "mjx-container") {
            addFormula(attribute(tag, "aria-label"), name, attribute(tag, "display") === "true")
            return
        }
        if (awaitingSummary && !summary && name !== "summary") startFold("Details")   // it has no title
        if (INLINE_TAGS.hasOwnProperty(name)) {
            var plain = INLINE_TAGS[name]
            openInline("<" + plain + ">", "</" + plain + ">")
            return
        }
        switch (name) {
        case "a":
            if (hasClass(tag, "footnote-backref")) { skipElement(name); return }
            var href = fullUrl(attribute(tag, "href"), base)
            if (href !== "") openInline("<a href=\"" + hrefText(href) + "\">", "</a>")
            return
        case "span":
            if (hasClass(tag, "footnote-back-link")) skipElement(name)
            else if (hasClass(tag, "mjx-math")) addFormula(attribute(tag, "aria-label"), name, false)
            else if (hasClass(tag, "mjpage__block")) {
                var formula = /class="mjx-math"[^>]*aria-label="([^"]*)"/.exec(html.substr(pos, 4000))
                if (formula) addFormula(decodeEntities(formula[1]), name, true)
            }
            return
        case "code": case "kbd": case "samp": case "tt":
            openInline("<font color=\"" + CODE_COLOR + "\">", "</font>")
            return
        case "sup": case "sub":
            raised.push({ name: name, at: text.length })
            return
        case "br":
            put("<br>")
            return
        case "img":
            addPicture(tag)
            return
        case "iframe":
            addEmbed(fullUrl(attribute(tag, "src"), base), "")
            if (!/\/>$/.test(tag)) skipElement(name)
            return
        case "video": case "audio":
            var media = attribute(tag, "src"), insides = /\/>$/.test(tag) ? "" : innerHtml(name)
            if (media === "") media = attribute((/<source[^>]*>/i.exec(insides) || [""])[0], "src")
            addEmbed(fullUrl(media, base), name === "video" ? "Video" : "Audio")
            return
        case "hr":
            flush()
            if (!table && !note && !hasClass(tag, "footnotes-sep")) add({ t: "hr", x: "" })
            return
        case "h1": case "h2": case "h3": case "h4": case "h5": case "h6":
            flush()
            type = "h"
            level = Number(name.charAt(1))
            anchor = attribute(tag, "id") || attribute(tag, "data-internal-id")
            return
        case "blockquote":
            flush()
            quotes++
            return
        case "ul": case "ol":
            flush()
            lists.push({ ordered: name === "ol", n: Number(attribute(tag, "start") || 1),
                         notes: hasClass(tag, "footnote-section") || hasClass(tag, "footnotes-list") })
            return
        case "li":
            flush()
            var list = lists[lists.length - 1]
            if (hasClass(tag, "footnote-item") || (list && list.notes)) {
                endNote()
                note = { id: attribute(tag, "id"), depth: lists.length, parts: [] }
                return
            }
            if (!list) { marker = "•"; return }
            var value = attribute(tag, "value")
            if (value !== "" && !isNaN(Number(value))) list.n = Number(value)
            marker = list.ordered ? (list.n++) + "." : "•"
            if (note || table) { put(marker + " "); marker = "" }
            return
        case "pre":
            flush()
            var code = decodeEntities(innerHtml(name).replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, ""))
                .replace(/^\n+|\s+$/g, "").replace(/\t/g, "    ")
            if (code === "") return
            if (table || note) { put(escapeText(code).replace(/\n/g, "<br>")); flush() }
            else add({ t: "code", x: code })
            return
        case "table":
            if (tableDepth++ > 0) return
            flush()
            if (note) return
            table = { rows: [], row: null, cell: null, span: 1, head: false, pictures: [] }
            return
        case "tr":
            if (table && tableDepth === 1) endRow()
            return
        case "td": case "th":
            if (!table || tableDepth !== 1) { flush(); return }
            endCell()
            table.cell = ""
            table.span = Math.min(12, Number(attribute(tag, "colspan")) || 1)
            if (name === "th" && table.rows.length === 0) table.head = true
            return
        case "figcaption": case "caption":
            flush()
            // A table's caption comes before its rows, a picture's after it.
            caption = { block: null, table: table }
            table = null
            return
        case "details":
            flush()
            boxes.push({ name: name, fold: true, folds: folds.length })
            awaitingSummary = true
            return
        case "summary":
            flush()
            summary = []
            return
        }
        if (BLOCK_TAGS.hasOwnProperty(name)) {
            flush()
            var box = { name: name, fold: false, folds: folds.length }
            if (hasClass(tag, "spoilers") || hasClass(tag, "spoiler")) {
                startFold("Spoiler")
                box.fold = true
            } else if (hasClass(tag, "llm-content-block")) {
                add({ t: "label", x: "Written by an AI" + (attribute(tag, "data-model-name")
                                     ? ": " + escapeText(attribute(tag, "data-model-name")) : "") })
            } else if (hasClass(tag, "iframe-widget")) {
                addEmbed("", "Interactive widget, only on the website")
            }
            if (name !== "p") boxes.push(box)
        }
    }
    function endNote() {
        if (!note) return
        flush()
        var done = note
        note = null
        if (done.id === "" || notes.hasOwnProperty(done.id) || done.parts.length === 0) return
        notes[done.id] = done.parts.join("<br><br>").replace(/[\uE001\uE002]/g, "")
        noteOrder.push(done.id)
    }
    function closeTag(name) {
        if (INLINE_TAGS.hasOwnProperty(name)) { closeInline("</" + INLINE_TAGS[name] + ">"); return }
        switch (name) {
        case "a":
            closeInline("</a>")
            return
        case "code": case "kbd": case "samp": case "tt":
            closeInline("</font>")
            return
        case "sup": case "sub":
            var from = raised.pop()
            if (!from) return
            var part = text.substr(from.at)
            if (part.indexOf("<") >= 0 || part.indexOf("\uE001") >= 0) return   // a footnote's link stays as it is
            var core = /^([\s\S]*?)([.,;:\s]*)$/.exec(decodeEntities(part))
            text = text.substr(0, from.at)
                 + escapeText((name === "sup" ? superscript(core[1]) : subscript(core[1])) + core[2])
            return
        case "h1": case "h2": case "h3": case "h4": case "h5": case "h6":
            flush()
            type = "p"
            anchor = ""
            return
        case "blockquote":
            flush()
            quotes = Math.max(0, quotes - 1)
            return
        case "ul": case "ol":
            flush()
            if (note && lists.length <= note.depth) endNote()
            lists.pop()
            marker = ""
            return
        case "li":
            flush()
            if (note && lists.length <= note.depth) endNote()
            marker = ""
            return
        case "table":
            if (tableDepth === 0 || --tableDepth > 0) return
            if (table) endTable()
            return
        case "tr":
            if (table && tableDepth === 1) endRow()
            return
        case "td": case "th":
            if (table && tableDepth === 1) endCell()
            return
        case "figcaption": case "caption":
            flush()
            if (caption) table = caption.table
            caption = null
            return
        case "summary":
            flush()
            var title = summary && summary.length > 0 ? summary.join("<br>") : "Details"
            summary = null
            if (awaitingSummary) startFold(title)
            return
        }
        if (name === "details" || BLOCK_TAGS.hasOwnProperty(name)) {
            flush()
            if (name === "p") return
            awaitingSummary = false
            for (var i = boxes.length - 1; i >= 0; i--) {
                if (boxes[i].name !== name) continue
                if (boxes[i].fold) folds = folds.slice(0, boxes[i].folds)
                boxes = boxes.slice(0, i)
                return
            }
        }
    }

    while (pos < len) {
        var lt = html.indexOf("<", pos)
        if (lt < 0) lt = len
        if (lt > pos) {
            var words = decodeEntities(html.substring(pos, lt)).replace(/[ \t\r\n\f]+/g, " ")
            if (awaitingSummary && !summary && !/^\s*$/.test(words)) startFold("Details")
            if (words === " " && /(^|\s|<br>)$/.test(text)) words = ""
            put(escapeText(words))
            pos = lt
            if (pos >= len) break
        }
        if (html.substr(pos, 4) === "<!--") {
            var end = html.indexOf("-->", pos)
            pos = end < 0 ? len : end + 3
            continue
        }
        var tag = /^<(\/?)([a-zA-Z][a-zA-Z0-9\-]*)(?:[^>"']|"[^"]*"|'[^']*')*>/.exec(html.substr(pos, 1000))
                  || /^<(\/?)([a-zA-Z][a-zA-Z0-9\-]*)(?:[^>"']|"[^"]*"|'[^']*')*>/.exec(html.substr(pos, 20000))
        if (!tag) {
            if (/^<[\/!?a-zA-Z]/.test(html.substr(pos, 2))) {    // broken or unknown markup
                var gt = html.indexOf(">", pos)
                pos = gt < 0 ? len : gt + 1
            } else {
                put("&lt;")
                pos++
            }
            continue
        }
        pos += tag[0].length
        if (tag[1]) closeTag(tag[2].toLowerCase())
        else openTag(tag[2].toLowerCase(), tag[0])
    }
    endNote()
    if (table) endTable()
    flush()

    // The footnotes, numbered, at the end.
    if (noteOrder.length > 0) {
        blocks.push({ t: "h", l: 2, x: "Footnotes", id: "footnotes" })
        for (var i = 0; i < noteOrder.length; i++) {
            blocks.push({ t: "note", m: (i + 1) + ".", x: notes[noteOrder[i]], id: noteOrder[i] })
        }
    }
    // Two rules in a row, or one at either end, say nothing.
    blocks = blocks.filter(function(b, i) {
        return b.t !== "hr" || (i > 0 && i < blocks.length - 1 && blocks[i - 1].t !== "hr"
                                && blocks[i + 1].id !== "footnotes")
    })
    return { blocks: blocks, notes: notes }
}
