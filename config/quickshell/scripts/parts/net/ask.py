"""Asks a DNS server directly, the old way (port 53) or encrypted (TLS on port 853), without the settings of this computer."""
import ipaddress, os, socket, ssl, struct, time

# addresses that belong to nobody (RFC 5737). If one of them answers, somebody on the way answers for everybody
NOBODY = ("192.0.2.53", "198.51.100.53")


def question(name, kind=1): return os.urandom(2) + struct.pack(">HHHHH", 0x100, 1, 0, 0, 0) + b"".join(bytes([len(x)]) + x.encode() for x in name.split(".")) + b"\0" + struct.pack(">HH", kind, 1)
def good(q, a): return len(a) > 11 and a[:2] == q[:2] and a[3] & 15 == 0 and struct.unpack(">H", a[6:8])[0] > 0
def plain(server, name, wait=2, port=53):
    """seconds it took, or None"""
    q = question(name)
    try:
        with socket.socket(socket.AF_INET6 if ":" in server else socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.settimeout(wait); t = time.monotonic(); s.connect((server, port)); s.send(q); a = s.recv(4096); return time.monotonic() - t if good(q, a) else None
    except OSError: return None


class Safe:
    """An encrypted connection, kept open for several questions, the way it is used"""
    def __init__(self, server, name, wait=4, port=853):
        self.s = ssl.create_default_context().wrap_socket(socket.create_connection((server, port), wait), server_hostname=name)
    def read(self, n):
        b = b""
        while len(b) < n:
            d = self.s.recv(n - len(b))
            if not d: raise OSError("closed")
            b += d
        return b
    def ask(self, name):
        q = question(name); t = time.monotonic(); self.s.sendall(struct.pack(">H", len(q)) + q); a = self.read(struct.unpack(">H", self.read(2))[0]); return time.monotonic() - t if good(q, a) else None
    def close(self): self.s.close()


def stolen(name="example.com"): return any(plain(n, name, 1.5) is not None for n in NOBODY)
def address(t):
    try: return str(ipaddress.ip_address(t.strip()))
    except ValueError: raise ValueError(f"{t} is not the address of a DNS server, like 1.1.1.1")
