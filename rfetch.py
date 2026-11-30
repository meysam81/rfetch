#!/usr/bin/env python3
"""rfetch.py URL: page HTML on stdout, "rfetch: <browser>" on stderr.
nodriver first; Camoufox only when nodriver hit a bot wall. Exit 0 = got the page, 2 = both walled (nodriver's copy printed), 64 = bad URL."""
import html, re, subprocess, sys
from urllib.parse import urlsplit

# Same wall check the test rounds scored with (agreed with hand-read truth on 492 of 492 pages).
WALL = re.compile(r"just a moment|attention required|are you a robot|access denied|^forbidden$|verifying you are human"
                  r"|security verification|403 forbidden", re.I)
MARK = re.compile(r"_cf_chl_opt|captcha-delivery")  # Cloudflare challenge / DataDome, in any language


def visible(h):
    title = (re.search(r"(?is)<title[^>]*>(.*?)</title>", h) or [None, ""])[1]
    t = re.sub(r"(?is)<(script|style|noscript|template|svg)\b.*?</\1>", " ", h)
    t = re.sub(r"(?s)<[^>]+>", " ", t)
    return html.unescape(title).strip(), re.sub(r"\s+", " ", html.unescape(t)).strip()


def is_wall(h):
    title, text = visible(h)
    if WALL.search(title) or WALL.search(text[:300]) and len(text) < 3000 or len(text) < 300:
        return True
    return bool(MARK.search(h)) and len(text) < 3000


def run(tool, url):
    cmd = ["xvfb-run", "-a", "-s", "-screen 0 1920x1080x24", sys.executable, "/app/fetch.py", tool, url]
    try:
        return subprocess.run(cmd, capture_output=True, text=True, errors="replace", timeout=110).stdout
    except subprocess.TimeoutExpired:
        return ""


def main():
    if len(sys.argv) != 2 or urlsplit(sys.argv[1]).scheme not in ("http", "https") or not urlsplit(sys.argv[1]).netloc:
        print("usage: rfetch http(s)://URL", file=sys.stderr); return 64
    url = sys.argv[1]
    first = run("nodriver", url)
    if not is_wall(first):
        print(first); print("rfetch: nodriver", file=sys.stderr); return 0
    second = run("camoufox", url)
    if not is_wall(second):
        print(second); print("rfetch: camoufox", file=sys.stderr); return 0
    print(first); print("rfetch: blocked", file=sys.stderr); return 2


if __name__ == "__main__":
    sys.exit(main())
