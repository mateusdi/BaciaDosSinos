"""Exercise team and proximity routing on isolated loopback matches."""
import os
import select
import socket
import struct
import subprocess
import sys
import time
from contextlib import ExitStack

READY = 2048
NEARBY = 8192
TEXT = b"BS\x02\x03"
VOICE = b"BS\x02\x04"


def observe(peers, duration=0.19):
    end = time.monotonic() + duration
    snapshots = {}
    received = []
    while time.monotonic() < end:
        for peer in select.select(peers, [], [], max(0, end - time.monotonic()))[0]:
            data = peer.recv(2048)
            index = peers.index(peer)
            if data[:4] == b"BS\x02\x02":
                snapshots[index] = data
            else:
                received.append((index, data))
    return snapshots, sorted(received)


def route(peers, packet, recipients):
    peers[0].send(packet)
    _, actual = observe(peers)
    # The server must overwrite the forged sender byte with its own ID.
    expected = [(i, packet[:5] + b"\x01" + packet[6:]) for i in recipients]
    if actual != expected:
        raise AssertionError((packet[:6], recipients, [(i, b[:6]) for i, b in actual]))


def check(binary, mode, size):
    with ExitStack() as stack:
        env = dict(os.environ, GAME_PORT="0", GAME_PROTOCOL="2",
                   GAME_PLAYERS=str(size), GAME_TICKS="300")
        proc = stack.enter_context(subprocess.Popen(
            [binary], env=env, stdout=subprocess.PIPE, text=True))
        stack.callback(proc.kill)
        port = int(proc.stdout.readline().split()[1].split(":")[1])
        peers = []
        for _ in range(size):
            peer = stack.enter_context(socket.socket(socket.AF_INET, socket.SOCK_DGRAM))
            peer.connect(("127.0.0.1", port))
            peers.append(peer)

        def inputs(seq, muted=()):
            for i, peer in enumerate(peers):
                flags = mode << 14
                if i not in muted:
                    flags |= NEARBY
                if seq > 4:
                    flags |= READY
                peer.send(struct.pack("<4sIbbhhHBBI", b"BS\x02\x01", seq,
                                      0, 0, 0, 0, flags, 3, 0, 0))

        inputs(1)
        states, _ = observe(peers)
        team = [0] if mode == 1 else list(range(0, size, 2))
        for i in range(size):
            state = states[i]
            expected = i + 1 if mode == 1 else i % 2 + 1
            if state[8] != i + 1 or state[15] >> 6 != mode or state[33] != expected:
                raise AssertionError("wrong player, mode or team")
        inputs(2)
        route(peers, TEXT + b"\x00\xffhello", team)
        inputs(3)
        route(peers, VOICE + b"\x00\xff" + bytes(320), team[1:])
        proximity = VOICE + b"\x01\xff" + bytes(320)
        inputs(4)
        route(peers, proximity, [])  # no proximity in lobby
        inputs(5)
        states, _ = observe(peers, 0.1)
        if len(states) != size or any(b[12] != 1 for b in states.values()):
            raise AssertionError("match did not start")
        # These lobby spawns alternate between the two map ends.
        inputs(6)
        route(peers, proximity, list(range(2, size, 2)))
        inputs(7, muted=[2])
        route(peers, proximity, list(range(4, size, 2)))
        inputs(8, muted=[0])
        route(peers, proximity, [])
        print(f"mode={mode} players={size} routing and privacy passed")


if __name__ == "__main__":
    for mode_id, players in [(1, 4), (2, 4), (0, 10)]:
        check(sys.argv[1], mode_id, players)
