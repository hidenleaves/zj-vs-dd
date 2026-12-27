"""Exercise an exported browser build against the local WebSocket room bundle.

Requires the loopback viewer and a disposable server log. Drives ordinary game
keys in independent Edge profiles, and reads only this test's room events.
"""
import argparse
import base64
from contextlib import ExitStack
from pathlib import Path
import re
import time
from playwright.sync_api import sync_playwright
from smoke_modes import Check


class Rooms:
    def __init__(self, browser, args):
        self.browser = browser
        self.url = f"http://127.0.0.1:{args.port}/"
        self.screens = args.screens
        self.log = args.server_log
        self.mark = len(self.log.read_bytes())
        self.clients = []

    def events(self):
        raw = self.log.read_bytes()[self.mark:].decode("utf8", errors="replace")
        assert not re.search(r"ROUND_ABORT|SCRIPT ERROR|^ERROR:", raw, re.M), "server stopped the round"
        return raw

    def until(self, expression, timeout=22):
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            match = re.search(expression, self.events())
            if match:
                print("OBSERVED", match.group().split()[0], flush=True)
                return match
            for page in self.clients:
                page.guard()
            self.clients[0].wait(125)
        raise RuntimeError("Timed out: " + expression.split()[0])

    def open_client(self):
        c = Check(self.browser, self.url, self.screens)
        self.clients.append(c)
        c.page.route("**/*", lambda route: route.continue_() if route.request.url.startswith(self.url) else route.abort())
        c.launch(2)
        c.key("Enter")
        self.until("PEER_HELLO")
        c.wait(1450)
        return c

    def relay(self):
        self.paired(True)

    def enter_draft(self):
        a = self.open_client()
        a.click(288, 315)
        code = self.until(r"ROOM_CREATE code=(\d{6})").group(1)
        a.snap("30_waiting")
        b = self.open_client()
        with a.expect("SELECT_READY"), b.expect("SELECT_READY"):
            b.click(438, 402)
            b.page.keyboard.type(code, delay=85)
            b.key("Enter")
        self.until("ROOM_JOIN")
        a.wait(850)
        return a, b

    def paired(self, relay=False):
        a, b = self.enter_draft()
        if not relay:
            a.key("Tab")
            a.wait(620)
        else:
            a.key("j")
            b.key("j")
            b.snap("30a_both_one", 640)
            assert "ROOM_BEGIN" not in self.events()
            # Visual column order, with a distinct bench on both sides.
            for c, indices in ((a, (3, 0)), (b, (4, 5))):
                for col in indices:
                    c.click(219 + col * 93, 581, delay=50)
                    c.wait(300)
            b.wait(620)
        # Xuanling against the boxer on the corridor stage.
        for c in (a, b):
            for _ in range(2):
                c.key("m", delay=50)
                c.wait(420)
        a.snap("31_host", 900)
        b.snap("32_guest")
        if relay:
            a.key("Enter")
            a.snap("32a_host_vote", 1500)
            # Only the visible roster may warm up before both players commit.
            for c in (a, b):
                assert not any(p.startswith("map") for p in c.mounted), c.mounted
                assert not any(s.startswith("MATCH_ASSETS_READY") for s in c.saw), c.saw
            # One swap on the final lineup keeps the starter and exchanges
            # only the two reserves. A second swap would undo this edit.
            b.key("u")
            b.snap("32b_new_bench", 950)
            a.snap("32c_vote_cleared", 650)
            assert "ROOM_BEGIN" not in self.events(), "unexpected start with stale bench"
        with a.expect("WEB_ARENA_READY"), b.expect("WEB_ARENA_READY"):
            b.key("Enter")
            b.wait(500)
            a.key("Enter")
        self.until("ROUND_GO")
        if relay:
            self.until(r"ROOM_BEGIN code=\d+ round=1 ticket=\[\d+, \d+, 3, 2, 1126, 1096\]")
            for c in (a, b):
                plans = [s for s in c.saw if s.startswith("MATCH_ASSETS_READY")]
                assert len(plans) == 1 and "slots=[2, 4, 0, 1, 6, 5]" in plans[0], plans
                assert [p for p in c.mounted if p.startswith("map")] == ["map2"], c.mounted
                assert len(c.mounted) == len(set(c.mounted)), c.mounted
            assert next(s for s in a.saw if s.startswith("MATCH_ASSETS_READY")) == plans[0]
            print("WEB_BENCH_INVALIDATED", flush=True)
        a.snap("33_host_intro", 1800)
        b.snap("34_guest_intro", 120)
        assert "map2" in a.mounted and "map2" in b.mounted, [a.mounted, b.mounted]
        a.wait(4300)
        # Both walk toward each other. P1 then keeps attacking an idle P2.
        b.page.keyboard.down("a")
        a.page.keyboard.down("d")
        b.wait(980)
        b.page.keyboard.up("a")
        a.snap("35_approach")
        # Three bouts can run to time. Walk back into range between strings.
        end = time.monotonic() + (277 if relay else 95)
        n = 0
        while time.monotonic() < end:
            if n % 14 < 10:
                a.key("u" if n % 24 == 6 else "j", delay=74)
            else:
                a.wait(85)
            n += 1
            a.wait(103)
            if n == 17:
                b.snap("36_guest_action", 40)
            if n == 28:
                a.snap("37_host_action", 40)
            if "ROUND_OVER" in self.events():
                break
        a.page.keyboard.up("d")
        self.until("ROUND_OVER", 3)
        a.snap("38_host_result", 4250)
        b.snap("39_guest_result")
        a.key("r")
        b.snap("40_invite", 660)
        a.snap("41_wait")
        with a.expect("WEB_ARENA_READY"), b.expect("WEB_ARENA_READY"):
            b.key("r")
        self.until(r"ROUND_GO code=\d+ round=2")
        b.snap("42_second_round", 1400)
        a.key("Escape")
        a.snap("43_left", 1200)
        b.snap("44_opponent_left", 900)
        self.until("ROOM_LEAVE|ROOM_CLOSE")
        a.guard()
        b.guard()

    @staticmethod
    def host_health(client):
        # Read the cyan segment on the 1280 x 720 HUD, without accessing game state.
        bar = client.page.screenshot(clip={"x": 110, "y": 70, "width": 450, "height": 8})
        return client.page.evaluate("""async data => {
            const image = new Image();
            image.src = "data:image/png;base64," + data;
            await image.decode();
            const ctx = new OffscreenCanvas(450, 8).getContext("2d");
            ctx.drawImage(image, 0, 0);
            const row = ctx.getImageData(0, 4, 450, 1).data;
            let cyan = 0;
            for (let i = 0; i < row.length; i += 4) {
                if (row[i+1] > 162 && row[i+2] > 150 && row[i+1] - row[i] > 60) cyan++;
            }
            return Math.round(100 * cyan / 428);
        }""", base64.b64encode(bar).decode("ascii"))

    def boxer(self):
        a, b = self.enter_draft()
        a.key("Tab")
        a.wait(820)
        for c in (a, b):
            for _ in range(3):
                c.key("m", delay=50)
                c.wait(420)
        with a.expect("WEB_ARENA_READY"), b.expect("WEB_ARENA_READY"):
            b.key("Enter")
            b.wait(520)
            a.key("Enter")
        self.until("ROUND_GO")
        a.wait(5800)
        for _ in range(15):
            if self.host_health(a) > 88:
                break
            a.wait(500)
        assert self.host_health(a) > 88, "no live health bar"
        for c in (a, b):
            assert "boxer" in c.mounted, c.mounted
        b.page.keyboard.down("a")
        a.page.keyboard.down("d")
        b.wait(720)
        a.page.keyboard.up("d")
        for _ in range(62):
            b.key("j", delay=82)
            b.wait(240)
            if 5 <= self.host_health(b) <= 40:
                break
            self.events()
        b.wait(920)
        b.page.keyboard.up("a")
        b.snap("boxer_before", 25)
        assert 0 < self.host_health(b) <= 42, "not in lethal range"
        b.page.keyboard.down("k")
        b.wait(330)
        b.key("l", delay=120)
        b.wait(170)
        b.page.keyboard.up("k")
        for i in range(7):
            a.snap(f"boxer_host_{i}", 295)
            b.snap(f"boxer_guest_{i}", 35)
        self.until("ROUND_OVER", 15)
        assert "result=P2 WINS" in self.events()
        b.snap("boxer_result", 470)
        for c in (a, b):
            c.guard()
            ends = [s for s in c.saw if s.startswith("FINISHER_CARD_END")]
            assert ends == ["FINISHER_CARD_END name=BoxerLanded ticks=180"], ends

    def elevated(self):
        a = self.open_client()
        with a.expect("SELECT_READY"):
            a.click(732, 315)
        self.until("ROOM_CPU")
        a.wait(425)
        a.key("Tab")
        for k in range(3):
            a.wait(540)
            a.key("m")
        a.snap("50_cpu_room", 900)
        with a.expect("WEB_ARENA_READY"):
            a.key("Enter")
        self.until("ROUND_GO")
        assert "map3" in a.mounted, a.mounted
        a.snap("51_cpu_intro", 1830)
        a.wait(3250)
        a.key("w", delay=170)
        a.snap("52_landed", 850)
        a.snap("53_pursuit", 1980)
        # Both the independent server and the browser must commit through KO.
        self.until("ROUND_OVER", 100)
        a.snap("54_room_result", 4250)
        with a.expect("WEB_ARENA_READY"):
            a.key("r")
        self.until(r"ROUND_GO code=\d+ round=2")
        a.snap("55_room_again", 760)
        a.key("Escape")
        a.snap("56_room_left", 900)
        self.until("ROOM_CLOSE")
        a.guard()

    def close(self):
        for c in self.clients:
            c.page.close()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--screens", type=Path, required=True)
    ap.add_argument("--port", type=int, default=18761)
    ap.add_argument("--server-log", type=Path, required=True)
    ap.add_argument("modes", choices=["elevated", "paired", "relay", "boxer"], nargs="+")
    args = ap.parse_args()
    args.screens.mkdir(exist_ok=True, parents=True)
    with ExitStack() as cleanup:
        pw = cleanup.enter_context(sync_playwright())
        browser = pw.chromium.launch(channel="msedge", headless=True, args=[
            "--enable-unsafe-swiftshader", "--disable-background-networking",
            "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
            "--disable-backgrounding-occluded-windows"])
        cleanup.callback(browser.close)
        for mode in args.modes:
            scene = Rooms(browser, args)
            try:
                getattr(scene, mode)()
                print("PASS", mode, flush=True)
            except Exception:
                for i, page in enumerate(scene.clients):
                    page.page.screenshot(path=args.screens / f"failure_{mode}_{i}.png")
                raise
            finally:
                scene.close()


if __name__ == "__main__":
    main()
