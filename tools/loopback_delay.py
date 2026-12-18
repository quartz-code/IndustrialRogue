"""A test-only loopback hop. No system routing or network settings change."""
import heapq
import random
import select
import socket
import threading
import time


class Delay(threading.Thread):
    def __init__(self, port, rtt, loss, seed):
        super().__init__(daemon=True)
        self.server = ("127.0.0.1", port)
        self.client = None
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1", 0))
        self.port = self.sock.getsockname()[1]
        self.delay = rtt / 2000
        self.loss = loss / 100
        self.rng = random.Random(seed)
        self.stop = threading.Event()
        self.sent = self.dropped = 0

    def run(self):
        queue = []
        while not self.stop.is_set():
            now = time.monotonic()
            while queue and queue[0][0] <= now:
                _, addr, data = heapq.heappop(queue)
                self.sock.sendto(data, addr)
                self.sent += 1
            timeout = min(.02, queue[0][0] - now) if queue else .02
            if not select.select([self.sock], [], [], timeout)[0]:
                continue
            data, addr = self.sock.recvfrom(65536)
            if addr != self.server and not self.client:
                self.client = addr
            if addr not in (self.server, self.client) or not self.client:
                continue
            if self.rng.random() < self.loss:
                self.dropped += 1
                continue
            dst = self.client if addr == self.server else self.server
            heapq.heappush(queue, (time.monotonic() + self.delay, dst, data))
        self.sock.close()

    def close(self):
        self.stop.set()
        self.join()
        print(f"RTT added {self.delay*2000} ms, sent {self.sent}, dropped {self.dropped}")
