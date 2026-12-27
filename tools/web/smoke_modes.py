"""Cold-load real non-story modes in Edge. Uses only the exported game and normal inputs.
Pass --port to test a running loopback preview. Its /ws route is required for online.
"""
import argparse
import contextlib
import functools
import http.server
import tempfile
import threading
import zipfile
from pathlib import Path
from playwright.sync_api import sync_playwright
from smoke import Handler, wait_for


class Check:
    def __init__(self, browser, url, screens):
        self.screens = screens
        self.errors = []
        self.mounted = []
        self.saw = []
        self.url = url
        self.page = browser.new_page(viewport={"width": 1280, "height": 720})
        self.page.on("pageerror", lambda e: self.errors.append(str(e)))
        self.page.on("console", self.log)
        self.key = self.page.keyboard.press
        self.click = self.page.mouse.click
        self.wait = self.page.wait_for_timeout

    def log(self, m):
        msg = m.text
        if m.type == "error" or any(s in msg for s in ("SCRIPT ERROR", "ERROR:", "Parse Error")):
            self.errors.append(msg)
            print(msg[:300], flush=True)
        if msg.startswith("WEB_MOUNT "):
            self.mounted.append(msg.split()[-1])
        if msg.startswith(("FINISHER_", "MENU_READY", "MATCH_ASSETS_", "WEB_MOUNT", "PEAKS ", "SELECT_READY", "WEB_ARENA", "TRAINING_READY")):
            print(msg, flush=True)
            self.saw.append(msg)

    def guard(self):
        assert not self.errors, self.errors[:4]

    def snap(self, label, ms=440):
        self.wait(ms)
        if self.screens:
            self.page.screenshot(path=self.screens / (label + ".png"), timeout=15000)
        self.guard()

    def expect(self, event):
        return wait_for(self.page, event)

    def launch(self, mode=0):
        self.mounted.clear()
        self.saw.clear()
        with self.expect("MENU_READY"):
            self.page.goto(self.url)
        self.wait(450)
        assert not self.mounted, self.mounted
        for _ in range(abs(mode)):
            self.key("ArrowDown" if mode > 0 else "ArrowUp")
            self.wait(220)
        self.guard()

    def tools(self):
        self.launch()
        self.snap("01_lobby")
        for num, key in enumerate(("F9", "F8")):
            self.key(key)
            self.snap("02_" + key, 740)
            with self.expect("MENU_READY"):
                self.key("Escape")
            self.wait(380)
        self.click(116, 374)
        self.snap("03_bindings")
        self.key("Escape")
        self.wait(450)
        assert not self.mounted, self.mounted
        self.guard()

    def tutorial(self):
        self.launch()
        with self.expect("WEB_ARENA_READY"):
            self.click(114, 301)
        self.snap("04_tutorial")
        assert set(self.mounted) == {"select", "battle", "fox", "alloy"}, self.mounted
        self.key("Enter")
        self.snap("05_steps")
        for key in ("a", "d", "w", "f"):
            self.key(key, delay=125)
            self.wait(400 if key != "w" else 1100)
        self.snap("06_steps", 1100)
        with self.expect("MENU_READY"):
            self.key("Escape")
        self.guard()

    def challenge(self):
        self.launch(3)
        with self.expect("PEAKS choose"):
            self.key("Enter")
        self.snap("07_route")
        assert set(self.mounted) == {"select", "battle"}, self.mounted
        self.key("a")  # ZJ -> Xuanling
        self.key("ArrowUp")
        self.snap("08_route_hard")
        with self.expect("PEAKS fight"):
            self.key("Enter")
        self.snap("09_challenge", 700)
        assert set(self.mounted) == {"select", "battle", "fox", "alloy"}, self.mounted
        self.wait(4900)
        for _ in range(15):
            self.key("r")
            self.wait(350)
            if any(s.startswith("PEAKS retry") for s in self.saw):
                break
        assert any(s.startswith("PEAKS retry") for s in self.saw), self.saw
        self.snap("10_challenge_retry")
        with self.expect("PEAKS fight"):
            self.key("Escape")
        self.snap("11_challenge_continues")
        self.guard()

    def relay(self):
        """Cold 6-unique-character match. No battle files before both locks."""
        self.launch(1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        self.wait(350)
        # Browser keyboard only. Deliberately draft all six members.
        self.key("a")
        self.key("j")
        self.key("j")  # A repeated confirmation cannot fill the next position.
        self.key("Enter")
        self.snap("relay_00_one", 340)
        assert self.mounted == ["select"], self.mounted
        # Keep both map ballots on the default until the draft is complete.
        for key in ["d", "d", "j", "d", "d", "j", ",", "ArrowRight",
                    "ArrowRight", ",", "ArrowRight", "ArrowRight"]:
            self.key(key)
            self.wait(95)
        self.snap("relay_01_edit")
        self.key("Enter")
        self.snap("relay_02_one_ready")
        assert self.mounted == ["select"], self.mounted
        self.key(",")
        self.snap("relay_03_ready")
        assert self.mounted == ["select"], self.mounted
        self.key("m")
        self.key("]")
        self.wait(250)
        # Both teams are automatically confirmed. Reorder each and restore.
        for key in ("d", "ArrowDown", "a", "ArrowUp"):
            self.key(key)
            self.wait(220)
        with self.expect("WEB_ARENA_READY"):
            self.key("Space")
        self.snap("relay_04_intro", 880)
        want = {"select", "battle", "map1", "fox", "naruto", "duelists", "solitude", "night", "boxer", "ink"}
        assert len(self.mounted) == len(want) and set(self.mounted) == want, self.mounted
        plans = [s for s in self.saw if s.startswith("MATCH_ASSETS_READY")]
        assert len(plans) == 1 and "slots=[2, 3, 5, 1, 4, 6]" in plans[0], self.saw
        self.wait(5500)
        self.page.keyboard.down("d")
        self.page.keyboard.down("ArrowLeft")
        self.wait(450)
        self.page.keyboard.up("ArrowLeft")
        self.page.keyboard.up("d")
        self.key("j", delay=120)
        self.snap("relay_05_duel", 190)
        assert len(self.mounted) == len(want), self.mounted

    def finale(self):
        """Play an actual Qingya round with keyboard inputs, check both video and KO."""
        self.launch(1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        self.wait(450)
        for key in ("Tab", "a", "a", "a", "a", "a"):
            self.key(key)
            self.wait(165)
        self.snap("film_00_choice")
        with self.expect("WEB_ARENA_READY"):
            self.key("Enter")
        assert set(self.mounted) == {"select", "battle", "boxer", "duelists", "solitude"}, self.mounted
        assert any("slots=[6, 1]" in s for s in self.saw), self.saw
        self.wait(5300)
        self.page.keyboard.down("d")
        self.wait(1050)
        for _ in range(14):
            self.key("j", delay=69)
            self.wait(380)
        self.page.keyboard.up("d")
        self.snap("film_01_before", 320)
        with self.expect("FINISHER_BEGIN"):
            self.page.keyboard.down("k")
            self.wait(150)
            self.key("l", delay=130)
            self.page.keyboard.up("k")
        with self.expect("FINISHER_END"):
            self.snap("film_02_profile", 285)
            self.snap("film_03_blade", 1345)
            self.snap("film_04_walk", 1715)
            self.snap("film_05_space", 1180)
        self.snap("film_06_ko", 1680)
        starts = [s for s in self.saw if s.startswith("FINISHER_BEGIN")]
        ends = [s for s in self.saw if s.startswith("FINISHER_END")]
        assert len(starts) == len(ends) == 1 and "ticks=162" in ends[0], self.saw
        assert int(ends[0].split("shown=")[-1]) >= 24, ends
        self.guard()

    def local(self):
        self.launch(1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        self.key("Tab")
        for _ in range(5):
            self.key("m")
            self.key("]")
            self.wait(185)
        self.snap("12_local_5")
        assert self.mounted == ["select"], self.mounted
        with self.expect("WEB_ARENA_READY"):
            self.key("Enter")
        self.snap("13_local_5", 650)
        assert set(self.mounted) == {"select", "battle", "map5", "boxer", "alloy", "arc"}, self.mounted
        self.wait(5400)
        self.page.keyboard.down("d")
        self.page.keyboard.down("ArrowLeft")
        self.wait(600)
        self.page.keyboard.up("d")
        self.page.keyboard.up("ArrowLeft")
        self.snap("14_local_players")
        self.key("Tab")
        self.snap("15_local_keys")
        self.guard()

    def archive(self):
        """Finish a real same-screen game, then reload the site and read its timeline."""
        self.launch(1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        self.key("Tab")
        self.wait(600)
        with self.expect("WEB_ARENA_READY"):
            self.key("Enter")
        self.wait(5500)
        self.page.keyboard.down("d")
        self.page.keyboard.down("ArrowLeft")
        self.wait(650)
        self.page.keyboard.up("ArrowLeft")
        # Inspect just the files made by this isolated browser profile.
        inspect_idb = """async () => {
          const wait = r => new Promise((resolve, reject) => {
            r.onsuccess = () => resolve(r.result); r.onerror = () => reject(r.error)
          })
          for (const name of await indexedDB.databases()) {
            if (!name.name || !name.name.startsWith('/')) continue
            const db = await wait(indexedDB.open(name.name))
            try {
              if (!db.objectStoreNames.contains('FILE_DATA')) continue
              const read = () => db.transaction('FILE_DATA').objectStore('FILE_DATA')
              const keys = await wait(read().getAllKeys())
              const path = keys.find(k => k.endsWith('/match_history.jsonl'))
              if (!path) continue
              const data = (await wait(read().get(path))).contents
              if (!data || !data.length) continue
              const first = JSON.parse(new TextDecoder().decode(data).trim().split('\\n')[0])
              const leaf = first.frame_file.split('/').pop()
              if (keys.some(k => k.endsWith('/match_frames/' + leaf)))
                return [first.mode, first.frame_count, first.duration_frames, first.result]
            } finally { db.close() }
          }
          return null
        }"""
        record = None
        for n in range(260):
            self.key("j", delay=74)
            self.wait(85)
            if n == 15:
                self.snap("50_local_attack")
            if n % 6 == 5:
                record = self.page.evaluate(inspect_idb)
                if record:
                    break
            self.guard()
        self.page.keyboard.up("d")
        self.snap("51_local_finish", 1100)
        print("BROWSER_ARCHIVE", record, flush=True)
        assert record and record[0] == "local" and record[1] == record[2] and record[1] > 80, record
        self.launch()
        self.key("F9")
        self.snap("52_reloaded_history", 800)
        self.click(850, 309)
        self.snap("53_reloaded_tape", 1550)
        self.key("ArrowDown")
        self.snap("54_reloaded_first_hit")
        self.key("End")
        self.snap("55_reloaded_last_frame")
        self.guard()

    def adventure(self):
        self.launch(-2)
        with self.expect("WEB_MOUNT story"):
            self.key("Enter")
        self.snap("story_title", 2200)
        assert {"battle", "select", "story"}.issubset(self.mounted)
        assert "story_walk" not in self.mounted
        with self.expect("WEB_MOUNT story_walk"):
            self.key("Enter")
        self.snap("story_prologue", 2800)
        self.key("Enter")
        self.wait(980)
        self.key("d", delay=380)
        self.snap("story_walk", 680)
        self.key("m")
        self.snap("story_map", 410)
        self.key("Escape")
        self.snap("story_back", 360)
        assert len(self.mounted) == len(set(self.mounted))
        assert not any(s.startswith("MATCH_ASSETS_READY") for s in self.saw), self.saw

    def practice_kit(self):
        self.launch(-1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        self.wait(320)
        for _ in range(5):
            self.key("a")
            self.wait(120)
        with self.expect("TRAINING_READY"):
            self.key("Enter")
        self.snap("training_qingya", 680)
        assert set(self.mounted) == {"battle", "select", "duelists", "boxer"}, self.mounted
        assert any("slots=[6, 1]" in s for s in self.saw), self.saw

    def training(self):
        self.launch(-1)
        with self.expect("SELECT_READY"):
            self.key("Enter")
        with self.expect("TRAINING_READY"):
            self.key("Enter")
        self.snap("16_training")
        for i in (1, 2, 3):
            self.key("F3")
            self.snap("17_practice_" + str(i), 620)
        self.key("Escape")
        self.snap("18_pause")
        self.guard()

    def online(self):
        self.launch(2)
        self.key("Enter")
        self.snap("19_online", 2300)
        assert not self.mounted, self.mounted
        with self.expect("SELECT_READY"):
            self.click(730, 315)
        self.wait(800)
        # New rooms default to an empty three-person team. This check
        # exercises the map and simultaneous entrances with a one-on-one CPU match.
        self.key("Tab")
        self.wait(650)
        self.key("m")
        self.snap("20_online_map", 820)
        with self.expect("WEB_ARENA_READY"):
            self.key("Enter")
        self.snap("21_online_duel", 3000)
        assert "map1" in self.mounted and "battle" in self.mounted, self.mounted
        self.key("d", delay=500)
        self.key("j", delay=90)
        self.snap("22_online_play", 700)
        self.key("Escape")
        self.snap("23_lobby", 1200)
        self.guard()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int)
    ap.add_argument("--screens", type=Path)
    ap.add_argument("--zip", type=Path, default=Path("build/web-fast.zip"))
    ap.add_argument("modes", nargs="*")
    args = ap.parse_args()
    modes = args.modes or ["tools", "tutorial", "challenge", "local", "training"]
    if "online" in modes and not args.port:
        ap.error("Online requires the local /ws preview (--port).")
    if args.screens:
        args.screens.mkdir(exist_ok=True, parents=True)
    with contextlib.ExitStack() as stack:
        port = args.port
        if not port:
            folder = stack.enter_context(tempfile.TemporaryDirectory())
            with zipfile.ZipFile(args.zip) as archive:
                archive.extractall(folder)
            handler = functools.partial(Handler, directory=folder)
            server = stack.enter_context(http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler))
            threading.Thread(target=server.serve_forever, daemon=True).start()
            stack.callback(server.shutdown)
            port = server.server_port
        pw = stack.enter_context(sync_playwright())
        browser = pw.chromium.launch(channel="msedge", headless=True,
                                     args=["--enable-unsafe-swiftshader", "--disable-background-networking"])
        stack.callback(browser.close)
        for mode in modes:
            assert mode in {"tools", "tutorial", "challenge", "local", "training", "online", "archive", "relay", "adventure", "finale", "practice_kit"}
            check = Check(browser, f"http://127.0.0.1:{port}/", args.screens)
            try:
                getattr(check, mode)()
                print("PASS", mode, flush=True)
            except Exception:
                if args.screens:
                    check.page.screenshot(path=args.screens / ("failure_" + mode + ".png"))
                raise
            finally:
                check.page.close()


if __name__ == "__main__":
    main()
