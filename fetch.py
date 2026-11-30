#!/usr/bin/env python3
"""fetch.py nodriver|camoufox URL: print the page's final HTML. Waits are the ones that won the bot-wall test rounds; change them only with a re-test."""
import asyncio, re, sys, time

tool, url = sys.argv[1:3]
CHAL = re.compile(r"just a moment|verifying you are human|verify you are human|attention required|security verification"
                  r"|are you a robot|access denied|pardon our interruption|human verification|checking your browser|one more step", re.I)
TEXT_LEN = "document.body ? document.body.innerText.length : 0"
CF_WALL = "_cf_chl_opt"  # on every Cloudflare challenge page in any language; titles get translated, this does not


def stable(length, limit=20):
    """Wait until body text exists and two reads agree, so a half-loaded page is never returned."""
    prev, end = -1, time.time() + limit
    while time.time() < end:
        try:
            n = length() or 0
        except Exception:
            n = 0
        if n > 0 and n == prev:
            return
        prev = n
        time.sleep(1.5)


def settle_html(html, limit=30):
    """Wait out a Cloudflare challenge. Reading HTML mid-redirect can raise: keep waiting."""
    time.sleep(3)
    end = time.time() + limit
    while time.time() < end:
        try:
            if CF_WALL not in html():
                return
        except Exception:
            pass
        time.sleep(2)


def camoufox():
    from camoufox.sync_api import Camoufox
    with Camoufox(headless=False, humanize=True, geoip=True, os="linux") as b:
        page = b.new_page()
        page.goto(url, wait_until="domcontentloaded", timeout=45000)
        settle_html(page.content)
        stable(lambda: page.evaluate(TEXT_LEN))
        print(page.content())


def nodriver():
    import nodriver as uc

    async def main():
        # ponytail: Chrome's own sandbox is off (it needs user namespaces); the locked-down container is the sandbox.
        # nodriver's switch is sandbox=False; no_sandbox=True is silently ignored.
        b = await uc.start(sandbox=False, browser_executable_path="/usr/bin/google-chrome", headless=False)
        tab = await b.get(url)

        async def ev(js, default):
            try:
                return await tab.evaluate(js)
            except Exception:
                return default
        await asyncio.sleep(4)
        html = await tab.get_content()
        if "captcha-delivery" in html:  # DataDome never clears unattended: hand off to Camoufox now
            print(html); b.stop(); return
        if CHAL.search(await ev("document.title", "") or ""):
            try:
                await tab.verify_cf()
            except Exception as e:
                print("verify_cf:", e, file=sys.stderr)
        end = time.time() + 30
        while time.time() < end and CHAL.search(await ev("document.title", "") or ""):
            await asyncio.sleep(2)
        prev, end = -1, time.time() + 20
        while time.time() < end:
            n = await ev(TEXT_LEN, 0) or 0
            if n > 0 and n == prev:
                break
            prev = n
            await asyncio.sleep(1.5)
        print(await tab.get_content())
        b.stop()
    uc.loop().run_until_complete(main())


dict(camoufox=camoufox, nodriver=nodriver)[tool]()
