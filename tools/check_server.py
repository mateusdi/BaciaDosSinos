"""Launch the real server and exercise protocol v1 with two local bots."""
import os
import socket
import struct
import subprocess
import sys
import time
from contextlib import ExitStack


def client(stack, address):
    sock = stack.enter_context(socket.socket(socket.AF_INET, socket.SOCK_DGRAM))
    sock.connect(address)
    sock.settimeout(1)
    return sock


def snapshot(sock):
    while True:
        data = sock.recv(2048)
        magic, tick, recipient, count = struct.unpack_from("<4sIBB", data)
        assert magic == b"BS\x01\x02" and tick % 2 == 0
        assert len(data) == 10 + 13 * count
        if count == 2:
            players = {pid: (ack, x, z) for pid, ack, x, z in
                       struct.iter_unpack("<BIii", data[10:])}
            return recipient, players


def check(binary):
    env = dict(os.environ, GAME_PROTOCOL="1", GAME_PORT="0", GAME_PLAYERS="2", GAME_TICKS="45")
    with ExitStack() as stack:
        process = stack.enter_context(subprocess.Popen(
            [binary], env=env, stdout=subprocess.PIPE, text=True))
        ready = process.stdout.readline()
        print(ready.strip())
        port = int(ready.split()[1].split(":")[1])
        a, b, extra = [client(stack, ("127.0.0.1", port)) for _ in range(3)]
        extra.send(b"malformed")
        extra.send(struct.pack("<4sIbb", b"BS\x01\x01", 1, 1, 0) + b"x")
        for seq in range(1, 7):
            for sock, direction in [(a, 1), (b, -1)]:
                sock.send(struct.pack("<4sIbb", b"BS\x01\x01", seq, direction, 0))
            time.sleep(1 / 30)
        first, left = snapshot(a)
        second, right = snapshot(b)
        assert first != second and left.keys() == right.keys() == {first, second}
        for state in (left, right):
            assert state[first][1] > 0 > state[second][1]
        extra.send(struct.pack("<4sIbb", b"BS\x01\x01", 1, 1, 0))
        extra.settimeout(0.25)
        try:
            extra.recv(2048)
        except socket.timeout:
            pass
        else:
            raise AssertionError("unexpected third peer")
        assert process.wait(timeout=4) == 0
        print(process.stdout.read().strip())


if __name__ == "__main__":
    check(sys.argv[1])
