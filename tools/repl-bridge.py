#!/usr/bin/env python3
"""Dev bridge for the web netrepl (roadmap Phase 4 step 9).

The engine's web build speaks the same spork netrepl wire protocol as
native, but over ONE WebSocket connection (browsers cannot listen on
TCP). This process pipes bytes between the two ends:

  editor client (TCP, e.g. Conjure on :9365)  <- raw netrepl bytes ->
  [this bridge]                               <- WS binary frames ->
  browser page running a fabula bundle

It is byte-transparent: the engine auto-detects the connection's
dialect (netcat lines / spork framing) from the first bytes exactly
like the native server, so the editor workflow is unchanged. A
connection whose first bytes look like an HTTP upgrade request becomes
the bridge's browser (page) side; anything else is an editor side.

One editor client at a time (the newest wins); pages replace pages the
same way. An editor that connects before a page queues its bytes.
Editor disconnect closes the page connection, so the engine resets its
session and the next client re-decides the dialect (native semantics).

Usage: tools/repl-bridge.py [--port N]
Default 9365 (spork netrepl / Conjure default). Keep it in sync with
FABULA_REPL_PORT when rebinding either side.
"""

import argparse
import base64
import hashlib
import select
import socket
import time as _time

GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
IDLE_TIMEOUT = 2.0  # seconds for the HTTP upgrade phase


def log(msg):
    print(f"[bridge {_time.strftime('%H:%M:%S')}] {msg}", flush=True)


def ws_frame(payload):
    # Server->client frames are unmasked (only browsers must mask).
    head = bytes([0x82])  # FIN + binary
    n = len(payload)
    if n < 126:
        head += bytes([n])
    elif n < 1 << 16:
        head += bytes([126]) + n.to_bytes(2, "big")
    else:
        head += bytes([127]) + n.to_bytes(8, "big")
    return head + payload


class WsStream:
    # Page -> bridge: browser frames are masked; defragment and unmask.
    def __init__(self):
        self.pending = b""

    def feed(self, data):
        self.pending += data

    def pop_frames(self):
        buf = self.pending
        pos = 0
        frames = []
        while True:
            if len(buf) - pos < 2:
                break
            b0, b1 = buf[pos], buf[pos + 1]
            masked = bool(b1 & 0x80)
            length = b1 & 0x7F
            pos += 2
            if length == 126:
                if len(buf) - pos < 2:
                    break
                length = int.from_bytes(buf[pos : pos + 2], "big")
                pos += 2
            elif length == 127:
                if len(buf) - pos < 8:
                    break
                length = int.from_bytes(buf[pos : pos + 8], "big")
                pos += 8
            mask = b"\x00\x00\x00\x00"
            if masked:
                if len(buf) - pos < 4:
                    break
                mask = buf[pos : pos + 4]
                pos += 4
            if len(buf) - pos < length:
                break
            payload = bytes(b ^ mask[i % 4] for i, b in enumerate(buf[pos : pos + length]))
            pos += length
            frames.append((b0 & 0x0F, payload, bool(b0 & 0x80)))
        self.pending = buf[pos:]
        return frames


class State:
    FRESH = "fresh"        # first bytes not seen yet
    HANDSHAKE = "handshake"  # HTTP upgrade in progress
    PAGE = "page"
    EDITOR = "editor"

    def __init__(self, name):
        self.name = name
        self.kind = State.FRESH
        self.http = b""
        self.since = 0.0
        self.ws = WsStream()
        self.queue = b""  # editor bytes waiting for the page


def drop(srv_states, sock, why):
    st = srv_states.pop(sock, None)
    if st is None:
        return
    try:
        sock.close()
    except OSError:
        pass
    log(f"{st.kind} {st.name} dropped ({why})")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=9365)
    ap.add_argument("--host", default="127.0.0.1")
    args = ap.parse_args()

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((args.host, args.port))
    srv.listen(4)
    srv.setblocking(False)
    import time  # noqa: F401  (loop-local monotonic clock)
    log(f"listening on {args.host}:{args.port} (TCP editor clients <-> WebSocket page)")

    states = {}
    page = None
    editor = None

    import time

    def close_page(why):
        nonlocal page
        if page is None:
            return
        st = states.get(page)
        try:
            if st is not None and st.kind == State.PAGE:
                page.sendall(bytes([0x88, 0]))  # clean close frame
        except OSError:
            pass
        drop(states, page, why)
        page = None

    # The engine reconnects after a page close; nothing more to do.

    try:
        while True:
            try:
                readable, _, _ = select.select([srv] + list(states), [], [], 0.5)
            except OSError:
                # A socket died mid-select: prune by fileno liveness.
                for sock in list(states):
                    try:
                        sock.fileno()
                    except OSError:
                        states.pop(sock, None)
                continue
            if srv in readable:
                conn, addr = srv.accept()
                conn.setblocking(False)
                states[conn] = State(f"{addr[0]}:{addr[1]}")
                states[conn].since = time.monotonic()
            for sock in readable:
                if sock is srv:
                    continue
                st = states.get(sock)
                if st is None:
                    continue
                try:
                    data = sock.recv(1 << 16)
                except BlockingIOError:
                    continue
                except OSError:
                    drop(states, sock, "recv error")
                    continue
                if not data:
                    # EOF: editors detach the page (engine resets its
                    # session); pages just drop.
                    if sock is editor:
                        editor = None
                        close_page("editor disconnected")
                    drop(states, sock, "eof")
                    continue

                if st.kind == State.FRESH:
                    if data[:2] != b"GE":
                        st.kind = State.EDITOR
                        if editor is not None:
                            old = editor
                            editor = None
                            drop(states, old, "superseded by a newer editor")
                        editor = sock
                        log(f"editor connected {st.name}")
                        if data:
                            if page is not None:
                                try:
                                    page.sendall(ws_frame(data))
                                except OSError:
                                    close_page("page closed")
                            else:
                                st.queue += data
                        continue
                    st.kind = State.HANDSHAKE
                    st.http = b""
                    st.since = time.monotonic()

                if st.kind == State.HANDSHAKE:
                    st.http += data
                    end = st.http.find(b"\r\n\r\n")
                    if end < 0:
                        if time.monotonic() - st.since > IDLE_TIMEOUT:
                            drop(states, sock, "slow http upgrade")
                        continue
                    key = ""
                    for line in st.http[:end].split(b"\r\n"):
                        if line.lower().startswith(b"sec-websocket-key:"):
                            key = line.split(b":", 1)[1].strip().decode("ascii")
                            break
                    if not key:
                        drop(states, sock, "missing websocket key")
                        continue
                    accept = base64.b64encode(
                        hashlib.sha1((key + GUID).encode("ascii")).digest()
                    ).decode("ascii")
                    resp = (
                        "HTTP/1.1 101 Switching Protocols\r\n"
                        "Upgrade: websocket\r\n"
                        "Connection: Upgrade\r\n"
                        f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
                    ).encode("ascii")
                    try:
                        sock.sendall(resp)
                    except OSError:
                        drop(states, sock, "handshake send failed")
                        continue
                    st.kind = State.PAGE
                    close_page("superseded by a newer page")
                    page = sock
                    log(f"page connected {st.name}")
                    st_e = states.get(editor) if editor is not None else None
                    if st_e is not None and st_e.queue:
                        try:
                            sock.sendall(ws_frame(st_e.queue))
                        except OSError:
                            close_page("page closed")
                        st_e.queue = b""
                    continue

                if st.kind == State.PAGE:
                    st.ws.feed(data)
                    for opcode, payload, fin in st.ws.pop_frames():
                        if opcode == 0x8:
                            drop(states, sock, "page close frame")
                            page = None
                            break
                        if opcode == 0x9:  # ping -> pong
                            try:
                                sock.sendall(bytes([0x8A]) + bytes([
                                    (0x80 | len(payload)) if len(payload) < 126 else 126
                                ]) + (payload if len(payload) < 126 else b""))
                            except OSError:
                                close_page("page closed")
                        if opcode in (0x1, 0x2, 0x0):
                            if editor is None:
                                continue  # page bytes with no editor: dropped
                            try:
                                editor.sendall(payload)
                            except OSError:
                                old = editor
                                editor = None
                                drop(states, old, "send error")
                    continue

                # State.EDITOR
                if page is None:
                    st.queue += data
                    if len(st.queue) > 1 << 20:
                        log("editor queue overflow: keeping the tail")
                        st.queue = st.queue[-4096:]
                else:
                    try:
                        page.sendall(ws_frame(data))
                    except OSError:
                        close_page("page closed")
    except KeyboardInterrupt:
        log("bye")
    finally:
        srv.close()


if __name__ == "__main__":
    main()
