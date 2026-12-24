#!/usr/bin/env python3
"""A stand-in for the two forums, for the tests.

    fake-forum.py PORT           answers with made-up posts and comments
    fake-forum.py PORT --relay   passes the app's requests on to the real
                                 forums, headers and all, and their answers
                                 back (needs curl; for a check by hand)

The app posts its GraphQL to /lw and /af. The posts and comments here are
written for the tests, in the shapes of markup the forums' posts have.
Every request is written to standard output as one line.
"""
import http.server
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SITES = {"lw": "https://www.lesswrong.com", "af": "https://www.alignmentforum.org"}
PORT = int(sys.argv[1])
RELAY = "--relay" in sys.argv[2:]
PAGES = 2       # how many pages of 25 each list has


def post_id(forum, label, n):
    return (forum + label + "0" * 17)[:14] + "%03d" % n


def listed(forum, label, n):
    """The n:th post of the list called label."""
    return {
        "_id": post_id(forum, label, n), "title": "%s %s %d" % (forum.upper(), label, n),
        "pageUrl": "%s/posts/%s/x" % (SITES[forum], post_id(forum, label, n)),
        "postedAt": "2026-12-%02dT12:00:00.000Z" % (24 - n % 20),
        "lastCommentedAt": "2026-12-24T12:00:00.000Z",
        "baseScore": 100 - n, "afBaseScore": 10, "commentCount": n % 4, "readTimeMinutes": n + 1,
        "url": "https://example.org/original" if n == 2 else None,
        "question": n == 3, "af": forum == "af", "curatedDate": None,
        "user": None if n == 4 else {"_id": "writer%d" % n, "displayName": "Writer & Co %d" % n},
        "coauthors": [{"displayName": "Second"}] if n == 1 else [],
        "contents": {"plaintextDescription": "> Opening *lines* of post %d.\n\nMore text." % n},
    }


def answer_list(forum, variables):
    view, options = next(iter(variables["s"].items()))
    label = view
    if "after" in options:
        label += "Since"
    if "filterSettings" in options:
        label += "Ai"
    if view == "userPosts":
        label = "by" + options["userId"][-1]
    first = variables["o"]
    # Each page repeats the last post of the one before, as happens when a
    # new post arrives in between.
    numbers = [n - 1 if first and n == first else n for n in range(first, first + variables["n"])]
    if first >= PAGES * variables["n"]:
        numbers = []
    return {"posts": {"results": [listed(forum, label, n) for n in numbers]}}


def answer(forum, request):
    query, variables = request["query"], request["variables"]
    if "search(" in query:
        words = variables["q"]
        return {"search": {"results": [] if words == "nothing" or variables["o"] else
                           [{"post": listed(forum, "found", n)} for n in range(3)] + [{"post": None}]}}
    if "comments(" in query:
        with open(os.path.join(HERE, "fixtures", "comments.json"), encoding="utf-8") as f:
            return {"comments": {"results": json.load(f)}}
    if "post(" in query:
        n = int(variables["id"][-3:]) if variables["id"][-3:].isdigit() else 0
        found = listed("af" if variables["id"].startswith("af") else "lw", "post", n)
        found["_id"] = variables["id"]
        found["title"] = "Whole post " + variables["id"][-3:]
        with open(os.path.join(HERE, "fixtures", "post.html"), encoding="utf-8") as f:
            html = f.read().replace("https://pictures.example", "http://127.0.0.1:%d/pictures" % PORT)
        found["contents"] = {"html": html if n != 9 else ""}
        return {"post": {"result": found if n != 8 else None}}
    return answer_list(forum, variables)


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def reply(self, status, body, kind="application/json"):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "public, max-age=86400")
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        body = self.rfile.read(int(self.headers["Content-Length"]))
        forum = self.path.strip("/")
        print("POST %s agent=%s %s" % (forum, self.headers["User-Agent"], body.decode()), flush=True)
        if RELAY:
            self.relay(forum, body)
            return
        # The forums take nothing but this, not even with ";charset=UTF-8".
        if self.headers["Content-Type"] != "application/json":
            self.reply(400, b'{"errors":[{"message":"POST body missing, invalid Content-Type, '
                            b'or JSON object has no keys."}]}')
            return
        request = json.loads(body)
        if "curated" in request["variables"].get("s", {}) and forum == "af":
            self.reply(429, b"slow down")
            return
        self.reply(200, json.dumps({"data": answer(forum, request)}).encode())

    def relay(self, forum, body):
        """Sends the request on as the app wrote it: tidying it here would
        hide what the forums don't accept."""
        command = ["curl", "-s", "-m", "40", "--http1.1", "-D", "-", "--suppress-connect-headers"]
        for name, value in self.headers.items():
            if name.lower() not in ("host", "content-length", "connection"):
                command += ["-H", "%s: %s" % (name, value)]
        # curl's own additions, unless the app sent them.
        for name in ("Accept", "User-Agent", "Content-Type"):
            if name not in self.headers:
                command += ["-H", name + ":"]
        got = subprocess.run(command + ["--data-binary", "@-", SITES[forum] + "/graphql"],
                             input=body, stdout=subprocess.PIPE).stdout
        status, kept = 502, []
        while got.startswith(b"HTTP/"):
            head, _, got = got.partition(b"\r\n\r\n")
            lines = head.decode("latin-1").split("\r\n")
            status = int(lines[0].split()[1])
            kept = [line.split(": ", 1) for line in lines[1:]
                    if line.lower().startswith(("content-type:", "content-encoding:", "set-cookie:"))]
        print("ANSWER %s %d, %d bytes %s" % (forum, status, len(got), [k[0] for k in kept]), flush=True)
        self.send_response(status)
        for name, value in kept:
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(got)))
        self.end_headers()
        self.wfile.write(got)

    def do_GET(self):
        print("GET %s agent=%s" % (self.path, self.headers["User-Agent"]), flush=True)
        if self.path.startswith("/pictures/") and "missing" not in self.path:
            with open(os.path.join(HERE, "..", "icons", "172x172", "ainews.png"), "rb") as f:
                self.reply(200, f.read(), "image/png")
        else:
            self.reply(404, b"", "text/plain")

    def log_message(self, *args):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
