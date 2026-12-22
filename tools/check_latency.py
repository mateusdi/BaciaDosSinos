"""Test prediction recovery through a lossy loopback UDP relay.

Run python tools/check_latency.py SERVER_BINARY GODOT_BINARY after building
the native extension. Both binaries must be executable on the current host.
"""
import heapq
import math
import os
from pathlib import Path
import re
import select
import socket
import struct
import subprocess
import sys
import time
from contextlib import ExitStack

ROOT = Path(__file__).resolve().parents[1]
LOCAL = "127.0.0.1"
# One-way milliseconds. The 90 to 10 transition also reorders snapshots.
DELAYS = (50, 90, 10, 55, 45, 60, 40, 50, 50, 50)


def check(server, godot):
    with ExitStack() as stack:
        def spawn(args, **kwargs):
            proc = stack.enter_context(subprocess.Popen(
                args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                text=True, **kwargs))
            stack.callback(proc.kill)
            return proc

        env = dict(os.environ, GAME_PORT="0", GAME_PROTOCOL="2",
                   GAME_PLAYERS="2", GAME_TICKS="600", GAME_SECONDS="900",
                   GAME_SEED="42")
        rust = spawn([server], env=env)
        address = (LOCAL, int(rust.stdout.readline().split()[1].split(":")[1]))
        relay = stack.enter_context(socket.socket(socket.AF_INET, socket.SOCK_DGRAM))
        relay.bind((LOCAL, 0))
        client = spawn([godot, "--headless", "--path", str(ROOT / "game-client"),
                        "--", "--test", f"--port={relay.getsockname()[1]}"])
        deadline = time.monotonic() + 15
        counts = [0, 0]
        queue = []
        endpoint = None
        tick = ack = stale = 0
        positions = []
        while client.poll() is None:
            now = time.monotonic()
            if now >= deadline:
                raise TimeoutError("Godot smoke test timed out")
            while queue and queue[0][0] <= now:
                _, dest, packet = heapq.heappop(queue)
                relay.sendto(packet, dest)
                if dest == address or packet[12] != 1:
                    continue
                current = struct.unpack_from("<I", packet, 4)[0]
                if current <= tick:
                    stale += 1
                    continue
                tick = current
                seq, x, y, z = struct.unpack_from("<Ihhh", packet, 36)
                if seq < ack:
                    raise ValueError("ack moved backwards")
                ack = seq
                positions.append((x / 100, y / 100, z / 100))
            if not select.select([relay], [], [], 0.003)[0]:
                continue
            data, src = relay.recvfrom(2048)
            downstream = src == address
            if not downstream:
                endpoint = endpoint or src
                if src != endpoint:
                    continue
            counts[downstream] += 1
            index = counts[downstream]
            if index % 10 == 0:
                continue
            due = time.monotonic() + DELAYS[(index - 1) % 10] / 1000
            heapq.heappush(queue, (due, endpoint if downstream else address, data))

        log = client.stdout.read()
        print(log.strip())
        match = re.search(r"smoke snapshots=(\d+).*position=\(([^)]+)\)", log)
        if client.returncode or not match or "ERROR:" in log or int(match[1]) < 20:
            raise RuntimeError("Godot failed or received too few snapshots")
        if len(positions) < 20 or ack < 75 or not stale:
            raise RuntimeError("Insufficient movement or reordering coverage")
        movement = math.dist(positions[0], positions[-1])
        error = math.dist(tuple(map(float, match[2].split(","))), positions[-1])
        print(f"packets={counts} dropped={[n // 10 for n in counts]} "
              f"stale={stale} ack={ack} movement={movement:.2f}m final_error={error:.3f}m")
        if movement < 3 or not error <= 0.05:
            raise RuntimeError("Expected movement followed by convergence within 5 cm")


if __name__ == "__main__":
    check(*sys.argv[1:])
