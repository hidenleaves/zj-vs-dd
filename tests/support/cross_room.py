"""Run local Godot room tests. No APK or public endpoints.

Example: python tests/support/cross_room.py weak-team --godot godot
Import the project first. The guest uses mobile-preview controls. 'weak' runs
ENet with jitter, loss and a delay burst. 'ws-rejoin' closes the guest's
loopback socket during gameplay and checks the rejoin and new round.
"""

from pathlib import Path
from subprocess import Popen
import subprocess
import argparse
import tempfile
import os
import time
import socket
import random
import heapq
import threading
import uuid
import re

PROJ = Path(__file__).resolve().parents[2]
(PROJ / "artifacts").mkdir(exist_ok=True)
parser = argparse.ArgumentParser(
    description="Godot loopback room tests on three adjacent TCP/UDP ports."
)
parser.add_argument("mode", choices=["weak", "weak-team", "weak-film", "ws-rejoin"])
parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
parser.add_argument("--port", type=int, default=36551)
parser.add_argument("--logs", type=Path, default=None)
args = parser.parse_args()
EXE = args.godot
MODE = args.mode
PORT = args.port
assert 1024 <= PORT <= 65533
OUT = (args.logs or Path(tempfile.mkdtemp(prefix="zjdd-net-"))).resolve()
OUT.mkdir(parents=True, exist_ok=True)
print("Logs:", OUT, flush=True)
CODE = "cross_" + uuid.uuid4().hex + ".txt"
loop = "127.0.0.1"


def text(p):
    return p.read_text(encoding="utf-8", errors="replace") if p.exists() else ""


def start(key, args):
    env = dict(os.environ)
    env["APPDATA"] = str(OUT / key / "roaming")
    env["LOCALAPPDATA"] = str(OUT / key / "local")
    env["XDG_DATA_HOME"] = env["APPDATA"]
    env["HOME"] = env["LOCALAPPDATA"]
    Path(env["APPDATA"]).mkdir(parents=True, exist_ok=True)
    Path(env["LOCALAPPDATA"]).mkdir(parents=True, exist_ok=True)
    return Popen(
        [EXE, "--headless", "--path", PROJ, "--log-file", OUT / (key + ".log")] + args,
        cwd=PROJ,
        env=env,
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        stdout=(OUT / (key + ".txt")).open("w"),
        stderr=-2,
    )


def wait_for(log, token, timeout=20):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if token in text(log):
            return
        time.sleep(0.12)
    raise RuntimeError(f"No {token} in {log}: {text(log)[-250:]}")


def interrupt():
    import select

    cut = False
    with socket.socket() as server:
        server.bind((loop, PORT + 2))
        server.listen()
        server.settimeout(0.25)
        while not stop.is_set():
            try:
                client, _ = server.accept()
            except socket.timeout:
                continue
            with client, socket.create_connection((loop, PORT)) as upstream:
                try:
                    while not stop.is_set():
                        if (
                            not cut
                            and "CUT_READY" in text(OUT / "b.log")
                            and "CUT_READY" in text(OUT / "a.log")
                        ):
                            cut = True
                            print("CUT")
                            break
                        for peer in select.select([client, upstream], [], [], 0.01)[0]:
                            data = peer.recv(65535)
                            if not data:
                                raise EOFError
                            (upstream if peer is client else client).sendall(data)
                except (OSError, EOFError):
                    pass


def weak():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind((loop, PORT + 2))
    s.settimeout(0.001)
    srv = (loop, PORT)
    client = None
    q = []
    rng = random.Random(709)
    n = lost = gaps = 0
    while not stop.is_set():
        try:
            data, addr = s.recvfrom(65535)
            if addr != srv:
                client = addr
            dest = client if addr == srv else srv
            n += 1
            if n > 100 and rng.random() < 0.012:
                lost += 1
                continue
            if dest:
                delay = 0.045 + rng.uniform(-0.010, 0.010)
                if 500 <= n < 530:
                    delay += 0.17
                    gaps += 1
                heapq.heappush(q, (time.monotonic() + delay, dest, data))
        except (socket.timeout, ConnectionResetError):
            pass
        while q and q[0][0] <= time.monotonic():
            _, dest, data = heapq.heappop(q)
            s.sendto(data, dest)
    s.close()
    (OUT / "network.txt").write_text(
        f"packets={n} dropped={lost} 170ms_extra={gaps} one_way_ms=45+/-10",
        encoding="utf8",
    )


stop = threading.Event()
peers = []
thread = None
ws = "ws" in MODE
try:
    for name in ["a.log", "b.log", "server.log", "network.txt"]:
        if (OUT / name).exists():
            raise SystemExit("Choose an empty log directory")
    srv = start(
        "server",
        [
            "--",
            "--server",
            "--bind",
            loop,
            "--port",
            str(PORT),
            "--panel",
            str(PORT + 1),
            "--panel-bind",
            loop,
            "--transport",
            "ws" if ws else "enet",
        ],
    )
    peers.append(srv)
    wait_for(OUT / "server.log", "SERVER_READY")
    if not ws:
        thread = threading.Thread(target=weak)
        thread.start()
    else:
        thread = threading.Thread(target=interrupt)
        thread.start()
    for k, rate in (
        [("a", 90), ("b", 60)] if "team" in MODE else [("a", 30), ("b", 120)]
    ):
        time.sleep(0.85 if k == "b" else 0.1)
        port = PORT + 2 if k == "b" and thread else PORT
        args = [
            "--max-fps",
            str(rate),
            "--script",
            "res://tests/test_server_client.gd",
            "--",
            "--client",
            k,
            "--host",
            ("ws://" if ws else "") + loop,
            "--port",
            str(port),
            "--codefile",
            CODE,
        ]
        if "team" in MODE:
            args += ["--team-flow"]
        if "film" in MODE:
            args += ["--finisher"]
        if ws:
            args += ["--probe-rejoin"]
        if k == "b":
            args += ["--mobile-preview"]
        peers.append(start(k, args))
    for proc in peers[1:]:
        proc.wait(timeout=132)
    results = []
    for key in ["a", "b"]:
        report = text(OUT / (key + ".log"))
        print(
            "\n".join(
                x
                for x in report.splitlines()
                if re.match(
                    "^(FAIL|SCRIPT ERROR|ERROR|FREQUENCY|CHECKPOINT|CLIENT_RESULT|SERVER_CLIENT|DROP_REMATCH|FOCUS|TOUCH)",
                    x,
                )
            )[-1100:]
        )
        results.append(re.findall("CLIENT_RESULT role=. (.+)", report))
    if thread:
        stop.set()
        thread.join()
        print(text(OUT / "network.txt"))
    assert (
        all(p.returncode == 0 for p in peers[1:])
        and results[0]
        and results[0] == results[1]
    )
    assert all("SERVER_CLIENT_OK" in text(OUT / (k + ".log")) for k in ["a", "b"])
    assert all(
        not re.search(r"^(?:ERROR|SCRIPT ERROR):", text(OUT / (k + ".log")), re.M)
        for k in ["a", "b", "server"]
    )
    if not ws:
        assert "170ms_extra=30" in text(OUT / "network.txt")
    if ws:
        assert "ROOM_REJOIN" in text(OUT / "server.log")
    print("CROSS_OK", MODE)
finally:
    stop.set()
    (PROJ / "artifacts" / CODE).unlink(missing_ok=True)
    if thread:
        thread.join()
    for proc in peers:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=6)
