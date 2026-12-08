#!/usr/bin/env python3
"""Netrepl wire probe (spork netrepl framing + line dialect).

Client-side twin of the engine's Conjure-emulation test: sends the same
frames in the same order as fnl/conjure/client/janet/netrepl.fnl and
FIFO-pops reply chunks like fnl/conjure/remote/netrepl.fnl. Used by
scripts/web-repl to verify the browser bridge end to end; also handy
against native games.

Usage: tools/repl-probe.py [--port 9365] [--host 127.0.0.1]
Prints PASS/FAIL per check; exits 1 on any failure.
"""

import argparse
import socket
import sys
import time


def send_frame(sock, payload):
    sock.sendall(len(payload).to_bytes(4, "little"))
    sock.sendall(payload)


class Conjure:
    def __init__(self, host, port):
        self.sock = socket.create_connection((host, port), timeout=10)
        self.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.sock.setblocking(False)
        self.pending = b""
        # FIFO with Conjure's exact bookkeeping: insert at the front,
        # pop() takes the oldest; the callback slot pops before its
        # frame's prompt slot.
        self.queue = []
        self.last_cb = b""

    def send(self, payload, eval_cb=False, prompt=False):
        self.queue.insert(0, eval_cb)
        if prompt:
            self.queue.insert(0, False)
        send_frame(self.sock, payload)

    def eval_str(self, code):
        # client/janet/netrepl.fnl: one eval = 3 frames.
        self.send(b"\xFF(parser/where (dyn :parser) 1 1)")
        self.send(b'\xFEsource "/tmp/probe.janet"', prompt=True)
        payload = code.encode() + b"\n"
        self.send(payload, eval_cb=True, prompt=True)

    def recv_some(self):
        try:
            data = self.sock.recv(1 << 16)
            if not data:
                return False
            self.pending += data
        except BlockingIOError:
            return True
        except OSError:
            return False
        return True

    def pump(self, seconds=5.0):
        # Wait up to `seconds`; decode frames, pop slots; return the
        # chunk bound to an eval callback, or None.
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            self.recv_some()
            while len(self.pending) >= 4:
                plen = int.from_bytes(self.pending[:4], "little")
                if len(self.pending) < 4 + plen:
                    break
                payload = self.pending[4 : 4 + plen]
                self.pending = self.pending[4 + plen :]
                slot = self.queue.pop() if self.queue else False
                if slot:
                    self.last_cb = payload
                    return payload
            time.sleep(0.02)
        return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=9365)
    args = ap.parse_args()

    checks = []

    def check(name, ok, got=""):
        checks.append(ok)
        print(f"{'PASS' if ok else 'FAIL'}: {name} {got}")

    # --- spork framing (Conjure's wire) ---
    conj = Conjure(args.host, args.port)
    conj.send(b"Conjure")  # client name (no callback slot bound)
    conj.eval_str("(+ 40 2)")
    reply = conj.pump()
    check("spork eval (+ 40 2)", reply is not None and reply == b"42", repr(reply))
    conj.eval_str("(+ 2 2)")
    reply = conj.pump()
    check("spork eval (+ 2 2)", reply is not None and reply == b"4", repr(reply))
    conj.eval_str('(error "probe-boom")')
    reply = conj.pump()
    check("spork error path", reply is not None and b"probe-boom" in reply, repr(reply))
    conj.sock.close()
    time.sleep(0.2)  # let the far end see the disconnect

    # --- line protocol (netcat dialect; a fresh connection decides on
    # the first bytes, which is why this runs after the spork probe) ---
    try:
        s = socket.create_connection((args.host, args.port), timeout=10)
        s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        s.setblocking(False)
        s.sendall(b"(+ 3 4)\n")
        got = b""
        end = time.monotonic() + 5.0
        while time.monotonic() < end:
            try:
                data = s.recv(4096)
                if not data:
                    break
                got += data
                if b"\n" in got:
                    break
            except BlockingIOError:
                time.sleep(0.05)
        s.close()
        check("line eval (+ 3 4)", got.strip().startswith(b"= 7"), repr(got))
    except OSError as e:
        check("line eval (+ 3 4)", False, repr(e))

    ok = all(checks)
    print("PASSED" if ok else "FAILED")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
