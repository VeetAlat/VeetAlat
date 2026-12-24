# AI News for Sailfish OS

Two forums where people think hard about AI, **a tab for each**:
[LessWrong](https://www.lesswrong.com) and the
[AI Alignment Forum](https://www.alignmentforum.org). Whole posts and
their discussions open inside the app. Fewer hot takes, more footnotes.

Made by Valatalo. Unofficial: not made by or affiliated with either forum.

## The two tabs

Tap a tab at the bottom or swipe sideways. Each tab sorts the way the
forums themselves do, and remembers its own choice:

| Sort | What it shows |
|---|---|
| **Hot** | New and upvoted, like the forum's front page |
| **New** | Newest first |
| **Top** | Highest karma of the past week, month, year or of all time |
| **Active** | Latest comments first |
| **Curated** | Picked by the moderators |

**Pull down → Refresh both** updates both tabs. The lists go on as you
scroll, and the last ones are kept, so the app opens at once.

LessWrong also writes about reasoning, science and life, so its tab starts
with **Only about AI** (posts the forum has tagged AI). **All topics**
shows the rest.

## Reading

- Whole posts with pictures (tap to zoom), tables, code, quotes, folded
  sections and spoilers. Formulas are shown as text: `E = mc²`, `∑ᵢ₌₁ⁿ xᵢ`.
- Footnotes open at the bottom of the screen, without losing your place.
- **Contents** jumps to a heading, and a post left half read opens where
  you left it.
- Comments as threads, by top, new or oldest. Tap one to fold its replies.
- Links to other posts and comments on the forums open in the app, the
  rest in the browser.
- Tap a writer for their other posts.
- **Search** either forum.
- **Save for offline reading**: long-press a post, or pull down on it.
- Text size, opening lines in the lists and more in Settings.
- The cover shows the top posts of both tabs.

Reading only: to vote or comment, open the post in the browser.

## How it works

Both forums run ForumMagnum and answer questions at `/graphql`, open to
anyone ([their own guide](https://www.lesswrong.com/api/SKILL.md)). The app
asks for a list when you open or refresh it, and for a post when you open
it. The Alignment Forum's own interface only gives its members' comments,
so posts and comments come from LessWrong, which has every Alignment Forum
post with its whole discussion. If a forum asks for a break (too many
requests), the app says so and keeps what it has.

| File | What it does |
|---|---|
| `qml/js/forums.js` | the forums, their sorts and the questions to them |
| `qml/js/html.js` | a post's HTML → blocks the app can draw |
| `qml/js/latex.js` | formulas → text |
| `qml/js/threads.js` | comments → threads in reading order |
| `qml/js/cache.js` | what is kept on the phone |

Reading a post's HTML happens in a background thread (`worker.js`).

## Privacy

No account, tracking or servers of its own. The app talks to the two
forums and to the sites that hold the pictures in their posts. It runs
sandboxed (Sailjail) with only the Internet permission. It keeps the
latest lists, the last 60 posts you opened, the posts you saved and up to
60 MB of pictures; Settings → Delete all but saved posts clears the rest.

Posts and comments belong to the people who wrote them.

## Made with AI-assisted tools

This app has been created using AI generated code (Claude code).

## Building and installing

```sh
./build-rpm.sh aarch64      # Docker; the RPM lands in RPMS/
devel-su pkcon install-local ~/Downloads/ainews-0.1.1-1.aarch64.rpm
```

The icon is drawn by `icons/make-icon.py`.

## Tests

```sh
node tests/test_reader.js    # posts, formulas, comments, requests, links
tests/sdk-smoke-test.sh      # end to end in the Sailfish SDK (Docker)
```

The end-to-end test runs the app twice on Sailfish's own Qt and Silica
against `tests/fake-forum.py`, a stand-in for the forums with made-up
posts. Run 1 goes through both tabs, the sorts, a post with one of
everything in it, comments, search, a writer's posts, saving, settings and
errors. Run 2 checks what was remembered, and reads offline.

`tests/fake-forum.py PORT --relay` passes the app's requests on to the real
forums instead, to try the app against them from the SDK:
`AINEWS_SERVER=http://127.0.0.1:PORT ainews`.
