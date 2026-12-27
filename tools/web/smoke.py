"""Exercise the actual exported Web build with HTTP caching disabled."""
import contextlib
import functools
import http.server
import sys
import tempfile
import threading
import zipfile
from pathlib import Path
from playwright.sync_api import sync_playwright

requests = []
errors = []
mounts = []


class Handler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_GET(self):
        if self.path.endswith(".bin"):
            requests.append(self.path)
        super().do_GET()


def log(message):
    if message.type == "error":
        errors.append(message.text)
        print(message.text[:200], flush=True)
    if message.text.startswith("WEB_MOUNT "):
        mounts.append(message.text.split()[-1])


def wait_for(page, marker):
    return page.expect_console_message(predicate=lambda m: marker in m.text, timeout=30000)


def test(root):
    requests.clear()
    errors.clear()
    mounts.clear()
    handler = functools.partial(Handler, directory=root)
    with http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler) as server, sync_playwright() as pw, contextlib.ExitStack() as cleanup:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        cleanup.callback(server.shutdown)
        browser = pw.chromium.launch(channel="msedge", headless=True, args=["--enable-unsafe-swiftshader"])
        cleanup.callback(browser.close)
        page = browser.new_page(viewport={"width": 1280, "height": 720})
        page.on("pageerror", lambda exc: errors.append(str(exc)))
        page.on("console", log)
        url = f"http://127.0.0.1:{server.server_port}/"
        # Cursor offsets exercise the shipped visual order. In normal bouts
        # load both the chassis and the card. Training omits versus-only art.
        scenarios = [
            (0, 0, {"boxer", "alloy", "arc"}), (0, 0, {"boxer", "alloy", "arc"}),
            (4, 4, {"duelists", "night", "solitude"}), (2, 2, {"naruto", "ink"}),
            (9, 8, {"fox"}), (6, 6, {"spear", "pass", "umbrella"}),
            (8, 0, {"workshop", "boxer"}), (0, 0, {"boxer", "alloy"}),
        ]
        for attempt, (left, right, expected) in enumerate(scenarios):
            training = attempt == len(scenarios) - 1
            requests.clear()
            mounts.clear()
            with wait_for(page, "MENU_READY"):
                page.goto(url)
            assert not mounts
            assert bool(requests) == (attempt == 0), requests
            if training:
                page.keyboard.press('ArrowUp')
                page.wait_for_timeout(200)
            start = len(requests)
            with wait_for(page, "SELECT_READY"):
                page.keyboard.press("Enter")
            assert mounts == ["select"], mounts
            selection = len(requests) - start
            if not training:
                page.keyboard.press("Tab")  # Exercise the single-fighter route.
            for key, times in (("d", left), ("ArrowRight", right)):
                for _ in range(times):
                    page.keyboard.press(key)
                    page.wait_for_timeout(70)
            if attempt == 4:
                # The six in-game previews ship with select. Only mount a map
                # once when a match actually starts, even after cycling it.
                before_preview = len(requests)
                page.mouse.click(900, 650)
                page.wait_for_timeout(250)
                assert mounts == ["select"] and len(requests) == before_preview, mounts
                expected.add("map1")
            with wait_for(page, "TRAINING_READY" if training else "WEB_ARENA_READY"):
                if attempt == 4:
                    page.mouse.click(450, 653)
                else:
                    page.keyboard.press("Enter")
            page.wait_for_timeout(1200)
            print("chunks", start, selection, len(requests)-start-selection, "mounted", mounts, flush=True)
            assert set(mounts) == expected | {"select", "battle"}, mounts
            if attempt == 1:
                assert not requests, requests
            assert not errors, errors[:3]
        mounts.clear()
        with wait_for(page, "WEB_MOUNT video"):
            page.goto(url)
        page.wait_for_timeout(1000)
        assert mounts == ["video"], mounts
        assert not errors, errors[:3]
        print("Idle menu video OK")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        test(sys.argv[1])
    else:
        with tempfile.TemporaryDirectory() as folder:
            with zipfile.ZipFile("build/web-fast.zip") as archive:
                archive.extractall(folder)
            test(folder)
