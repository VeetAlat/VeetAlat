.pragma library
.import QtQuick.LocalStorage 2.0 as Sql

// What the app keeps on the phone, in one SQLite database in its own data
// directory (allowed by Sailjail): the last list of every view, the posts
// that were opened or saved, and the settings.

// Texts of posts that were only opened, not saved: the latest this many.
var KEPT_TEXTS = 60

var db = null

function open() {
    if (db) return db
    db = Sql.LocalStorage.openDatabaseSync("AINews", "", "AI News", 20000000)
    db.transaction(function(tx) {
        tx.executeSql("CREATE TABLE IF NOT EXISTS lists (key TEXT PRIMARY KEY, fetched REAL, json TEXT)")
        tx.executeSql("CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT)")
        // opened, saved: when (ms), 0 for not. place: the block last read.
        tx.executeSql("CREATE TABLE IF NOT EXISTS posts (id TEXT PRIMARY KEY, post TEXT, article TEXT, "
                      + "opened REAL DEFAULT 0, saved REAL DEFAULT 0, place INTEGER DEFAULT 0)")
    })
    return db
}
function rows(sql, values) {
    var out = []
    open().readTransaction(function(tx) {
        var rs = tx.executeSql(sql, values || [])
        for (var i = 0; i < rs.rows.length; i++) out.push(rs.rows.item(i))
    })
    return out
}
function run(sql, values) {
    open().transaction(function(tx) { tx.executeSql(sql, values || []) })
}
// Broken JSON is just something not in the cache.
function parsed(json) {
    try { return json ? JSON.parse(json) : null } catch (e) { return null }
}

// { fetched: ms, items: [...] } or null
function list(key) {
    var r = rows("SELECT fetched, json FROM lists WHERE key = ?", [key])
    var items = r.length > 0 ? parsed(r[0].json) : null
    return items ? { fetched: r[0].fetched, items: items } : null
}
function saveList(key, fetched, items) {
    run("INSERT OR REPLACE INTO lists (key, fetched, json) VALUES (?, ?, ?)", [key, fetched, JSON.stringify(items)])
}

function setting(key, fallback) {
    var r = rows("SELECT value FROM settings WHERE key = ?", [key])
    return r.length > 0 ? r[0].value : fallback
}
function setSetting(key, value) {
    run("INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)", [key, String(value)])
}

function ensure(tx, post) {
    tx.executeSql("INSERT OR IGNORE INTO posts (id, post) VALUES (?, ?)", [post.id, JSON.stringify(post)])
    tx.executeSql("UPDATE posts SET post = ? WHERE id = ?", [JSON.stringify(post), post.id])
}
// { post, article (null if its text isn't kept), saved, place } or null
function post(id) {
    var r = rows("SELECT post, article, saved, place FROM posts WHERE id = ?", [id])
    var p = r.length > 0 ? parsed(r[0].post) : null
    return p ? { post: p, article: parsed(r[0].article), saved: r[0].saved > 0, place: r[0].place } : null
}
function saveArticle(post, article) {
    open().transaction(function(tx) {
        ensure(tx, post)
        tx.executeSql("UPDATE posts SET article = ? WHERE id = ?", [JSON.stringify(article), post.id])
    })
}
function markOpened(post, when) {
    open().transaction(function(tx) {
        ensure(tx, post)
        tx.executeSql("UPDATE posts SET opened = ? WHERE id = ?", [when, post.id])
        tx.executeSql("UPDATE posts SET article = NULL WHERE saved = 0 AND article IS NOT NULL AND id NOT IN "
                      + "(SELECT id FROM posts WHERE article IS NOT NULL AND saved = 0 "
                      + "ORDER BY opened DESC LIMIT ?)", [KEPT_TEXTS])
    })
}
function markUnread(id) {
    run("UPDATE posts SET opened = 0, place = 0 WHERE id = ?", [id])
}
function setSaved(post, when) {
    open().transaction(function(tx) {
        ensure(tx, post)
        tx.executeSql("UPDATE posts SET saved = ? WHERE id = ?", [when, post.id])
    })
}
function setPlace(id, place) {
    run("UPDATE posts SET place = ? WHERE id = ?", [place, id])
}
function openedIds() {
    return rows("SELECT id FROM posts WHERE opened > 0").map(function(r) { return r.id })
}
function savedPosts() {
    return rows("SELECT post, article IS NOT NULL AS whole FROM posts WHERE saved > 0 ORDER BY saved DESC")
        .map(function(r) { return { post: parsed(r.post), whole: r.whole === 1 } })
        .filter(function(r) { return r.post !== null })
}
// Everything but the saved posts and the settings.
function clear() {
    open().transaction(function(tx) {
        tx.executeSql("DELETE FROM lists")
        tx.executeSql("DELETE FROM posts WHERE saved = 0")
        tx.executeSql("UPDATE posts SET opened = 0, place = 0")
    })
}
