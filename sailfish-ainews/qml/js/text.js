.pragma library

// Small pieces of text the pages share.

function relativeTime(ms, now) {
    if (!(ms > 0)) return ""
    var minutes = Math.floor((now - ms) / 60000)
    if (minutes < 1) return "just now"
    if (minutes < 60) return minutes + " min ago"
    var hours = Math.floor(minutes / 60)
    if (hours < 24) return hours + " h ago"
    var days = Math.floor(hours / 24)
    if (days === 1) return "yesterday"
    if (days < 7) return days + " days ago"
    var then = new Date(ms), today = new Date(now)
    var text = then.getDate() + "." + (then.getMonth() + 1) + "."
    return then.getFullYear() === today.getFullYear() ? text : text + then.getFullYear()
}
function karma(n) {
    return n < 0 ? "−" + (-n) : String(n)
}
function count(n, one, many) {
    return n + " " + (n === 1 ? one : many)
}
function readingTime(minutes) {
    if (!(minutes > 0)) return ""
    return minutes < 60 ? minutes + " min read"
                        : Math.floor(minutes / 60) + " h " + (minutes % 60 > 0 ? minutes % 60 + " min " : "") + "read"
}
function authors(post) {
    var names = [post.author || "Unknown"].concat(post.others || [])
    if (names.length <= 3) return names.join(", ")
    return names.slice(0, 2).join(", ") + " and " + (names.length - 2) + " others"
}
function host(url) {
    var m = /^https?:\/\/(?:www\.)?([^\/?#:]+)/i.exec(url)
    return m ? m[1] : ""
}
// Styled text for the screen: code in its colour.
function styled(text, codeColor) {
    return text.replace(/\uE000/g, String(codeColor))
}
function plain(styledText) {
    return styledText.replace(/<br>/g, " ").replace(/<[^>]*>/g, "").replace(/&nbsp;/g, " ")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&")
}
