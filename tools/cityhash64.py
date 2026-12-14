# CityHash64 (v1.1, jak w UE FNameBatch) w czystym Pythonie. Walidowane na hashach z AssetRegistry.bin gry.
M = (1 << 64) - 1
k0, k1, k2 = 0xc3a5c85c97cb3127, 0xb492b66fbe98f273, 0x9ae16a3b2f90404f
kMul = 0x9ddfea08eb382d69

def f64(s, i): return int.from_bytes(s[i:i + 8], "little")
def f32(s, i): return int.from_bytes(s[i:i + 4], "little")
def rot(v, n): return v if n == 0 else ((v >> n) | (v << (64 - n))) & M
def shiftmix(v): return (v ^ (v >> 47)) & M
def bswap(v): return int.from_bytes(v.to_bytes(8, "little"), "big")

def h16(u, v, mul=kMul):
    a = ((u ^ v) * mul) & M; a ^= a >> 47
    b = ((v ^ a) * mul) & M; b ^= b >> 47
    return (b * mul) & M

def h0to16(s):
    n = len(s)
    if n >= 8:
        mul = (k2 + n * 2) & M
        a = (f64(s, 0) + k2) & M; b = f64(s, n - 8)
        c = (rot(b, 37) * mul + a) & M; d = ((rot(a, 25) + b) * mul) & M
        return h16(c, d, mul)
    if n >= 4:
        mul = (k2 + n * 2) & M
        return h16((n + (f32(s, 0) << 3)) & M, f32(s, n - 4), mul)
    if n > 0:
        y = (s[0] + (s[n >> 1] << 8)) & M; z = (n + (s[n - 1] << 2)) & M
        return (shiftmix((y * k2 ^ z * k0) & M) * k2) & M
    return k2

def h17to32(s):
    n = len(s); mul = (k2 + n * 2) & M
    a = (f64(s, 0) * k1) & M; b = f64(s, 8); c = (f64(s, n - 8) * mul) & M; d = (f64(s, n - 16) * k2) & M
    return h16((rot((a + b) & M, 43) + rot(c, 30) + d) & M, (a + rot((b + k2) & M, 18) + c) & M, mul)

def weak(w, x, y, z, a, b):
    a = (a + w) & M; b = rot((b + a + z) & M, 21); c = a
    a = (a + x + y) & M; b = (b + rot(a, 44)) & M
    return (a + z) & M, (b + c) & M

def weak_s(s, i, a, b): return weak(f64(s, i), f64(s, i + 8), f64(s, i + 16), f64(s, i + 24), a, b)

def h33to64(s):
    n = len(s); mul = (k2 + n * 2) & M
    a = (f64(s, 0) * k2) & M; b = f64(s, 8); c = f64(s, n - 24); d = f64(s, n - 32)
    e = (f64(s, 16) * k2) & M; f = (f64(s, 24) * 9) & M; g = f64(s, n - 8); h = (f64(s, n - 16) * mul) & M
    u = (rot((a + g) & M, 43) + ((rot(b, 30) + c) * 9)) & M
    v = (((a + g) ^ d) + f + 1) & M
    w = (bswap(((u + v) & M) * mul & M) + h) & M
    x = (rot((e + f) & M, 42) + c) & M
    y = ((bswap(((v + w) & M) * mul & M) + g) * mul) & M
    z = (e + f + c) & M
    a = (bswap((((x + z) & M) * mul + y) & M) + b) & M
    b = (shiftmix((((z + a) & M) * mul + d + h) & M) * mul) & M
    return (b + x) & M

def cityhash64(s):
    n = len(s)
    if n <= 16: return h0to16(s)
    if n <= 32: return h17to32(s)
    if n <= 64: return h33to64(s)
    x = f64(s, n - 40); y = (f64(s, n - 16) + f64(s, n - 56)) & M
    z = h16((f64(s, n - 48) + n) & M, f64(s, n - 24))
    v0, v1 = weak_s(s, n - 64, n, z); w0, w1 = weak_s(s, n - 32, (y + k1) & M, x)
    x = (x * k1 + f64(s, 0)) & M
    pos = 0; rem = (n - 1) & ~63
    while True:
        x = (rot((x + y + v0 + f64(s, pos + 8)) & M, 37) * k1) & M
        y = (rot((y + v1 + f64(s, pos + 48)) & M, 42) * k1) & M
        x ^= w1
        y = (y + v0 + f64(s, pos + 40)) & M
        z = (rot((z + w0) & M, 33) * k1) & M
        v0, v1 = weak_s(s, pos, (v1 * k1) & M, (x + w0) & M)
        w0, w1 = weak_s(s, pos + 32, (z + w1) & M, (y + f64(s, pos + 16)) & M)
        z, x = x, z
        pos += 64; rem -= 64
        if rem == 0: break
    return h16((h16(v0, w0) + (shiftmix(y) * k1) + z) & M, (h16(v1, w1) + x) & M)

def fname_hash(name):
    lower = name.lower() if name.isascii() else name
    if lower.isascii(): return cityhash64(lower.encode("ascii"))
    return cityhash64(lower.encode("utf-16-le"))
