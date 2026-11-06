#!/usr/bin/env python3
"""A stand-in for an application-tier worker (uWSGI/Django, HHVM) for the web workload of findings/22: a threaded HTTP server that
holds HEAP_MB of anonymous memory, answers /app/<n> with a small JSON document after touching a random window of its heap and
doing a look-through cache access on memcached (text protocol, one connection per thread; set on miss).
Usage: peak_app.py PORT HEAP_MB [MEMCACHED_PORT]"""
import sys, json, random, socket, threading, time
from http.server import ThreadingHTTPServer, BaseHTTPRequestHandler
PORT = int(sys.argv[1]); HEAP = int(sys.argv[2]) << 20; MCPORT = int(sys.argv[3]) if len(sys.argv) > 3 else 0
heap = bytearray(HEAP)
for i in range(0, HEAP, 4096): heap[i] = 1          # touch every page
local = threading.local()
def mc():
    s = getattr(local, 'mc', None)
    if s is None and MCPORT:
        try:
            s = socket.create_connection(('127.0.0.1', MCPORT), timeout=2); local.mc = s
        except OSError: return None
    return s
def mc_get_set(key, val):
    s = mc()
    if not s: return False
    try:
        s.sendall(f'get {key}\r\n'.encode()); buf = b''
        while not buf.endswith(b'END\r\n'):
            c = s.recv(65536)
            if not c: raise OSError
            buf += c
        if buf.startswith(b'VALUE'): return True
        s.sendall(f'set {key} 0 300 {len(val)}\r\n'.encode() + val + b'\r\n')
        r = s.recv(64)
        return False
    except OSError:
        try: s.close()
        except Exception: pass
        local.mc = None; return False
class H(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def do_GET(self):
        n = random.randrange(1 << 20); off = random.randrange(0, HEAP - 65536, 4096)
        v = sum(heap[off:off + 65536:4096]); heap[off + 8] = (heap[off + 8] + 1) & 255
        items = [{'id': n + i, 'score': random.random(), 'tags': ['a' * (i % 7), 'b']} for i in range(40)]
        body = json.dumps({'path': self.path, 'items': items, 'v': v}).encode()
        hit = mc_get_set(f'k{n % 50000}', body) if MCPORT else None
        self.send_response(200); self.send_header('Content-Type', 'application/json'); self.send_header('Content-Length', str(len(body)))
        self.send_header('X-Cache', 'hit' if hit else 'miss'); self.end_headers(); self.wfile.write(body)
srv = ThreadingHTTPServer(('127.0.0.1', PORT), H); srv.daemon_threads = True; srv.request_queue_size = 1024
srv.serve_forever()
