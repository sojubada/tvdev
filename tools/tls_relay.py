#!/usr/bin/env python3
"""TLS 로 받아 평문 포트로 넘긴다(시험용, 이 기계 안에서만). python3 tools/tls_relay.py 받을포트 넘길포트 인증서 열쇠"""
import socket, ssl, sys, threading


def pump(a, b):
    try:
        while data := a.recv(65536):
            b.sendall(data)
    except OSError:
        pass
    for s in (a, b):
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


def serve(raw, ctx, port):
    try:
        raw.settimeout(20)
        s = ctx.wrap_socket(raw, server_side=True)
        s.settimeout(None)
        up = socket.create_connection(("127.0.0.1", port))
    except OSError as e:
        print("tls 실패", e, flush=True)
        raw.close()
        return
    print("tls 연결", s.version(), flush=True)
    threading.Thread(target=pump, args=(up, s), daemon=True).start()
    pump(s, up)


if __name__ == "__main__":
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(sys.argv[3], sys.argv[4])
    l = socket.create_server(("127.0.0.1", int(sys.argv[1])))
    while True:
        threading.Thread(target=serve, args=(l.accept()[0], ctx, int(sys.argv[2])), daemon=True).start()
