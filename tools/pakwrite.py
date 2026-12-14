# Zapis legacy .pak v11 (UE5): bez szyfrowania i kompresji, wpisy zakodowane, indeks hashy sciezek + pelny indeks katalogow.
# Uzycie: pakwrite.py <out.pak> <srcdir> [mount]  (pliki z srcdir trafiaja pod sciezki wzgledne; mount domyslnie ../../../)
# Hash sciezki: FNV64 w wariancie UE (stale zamienione), po lowercase, UTF-16LE. Walidacja: pakwrite.py --check <pak gry>.
import struct, sys, os, hashlib

MAGIC = 0x5A6F12E1
VERSION = 11

def fnv64(data, seed):
    h = (0xcbf29ce484222325 + seed) & 0xFFFFFFFFFFFFFFFF
    for b in data:
        h ^= b; h = (h * 0x00000100000001b3) & 0xFFFFFFFFFFFFFFFF
    return h

def path_hash(path, seed):
    return fnv64(path.lower().encode("utf-16-le"), seed)

def fstr(s):
    b = s.encode("ascii") + b"\0"; return struct.pack("<i", len(b)) + b

def build(out_path, files, mount="../../../", seed=0):
    """files: lista (sciezka_w_paku, bytes)."""
    out = bytearray(); encoded = bytearray(); locations = {}
    for path, data in files:
        sha = hashlib.sha1(data).digest(); off = len(out)
        out += struct.pack("<qqqI", 0, len(data), len(data), 0) + sha + b"\0" + struct.pack("<I", 0)  # lokalny naglowek (offset 0, jak UnrealPak)
        out += data
        locations[path] = len(encoded)
        encoded += struct.pack("<III", 0xE0000000, off, len(data))  # offset32 | uncompressed32 | size32, metoda 0
    # pelny indeks katalogow: katalog -> {plik: lokalizacja}; plus katalogi nadrzedne (puste)
    dirs = {}
    for path in locations:
        d, _, f = path.rpartition("/"); d = d + "/" if d else "/"
        dirs.setdefault(d, {})[f] = locations[path]
        parts = d.strip("/").split("/") if d != "/" else []
        for i in range(len(parts)):
            dirs.setdefault("/".join(parts[:i]) + "/" if i else "/", {})
    def dir_index():
        b = struct.pack("<i", len(dirs))
        for d in sorted(dirs):
            b += fstr(d) + struct.pack("<i", len(dirs[d]))
            for f, loc in sorted(dirs[d].items()): b += fstr(f) + struct.pack("<i", loc)
        return b
    fdi = dir_index()
    phi = struct.pack("<i", len(locations))
    for path, loc in sorted(locations.items()): phi += struct.pack("<Qi", path_hash(path, seed), loc)
    phi += fdi  # "przyciety" indeks katalogow czytany razem z hashami
    # indeks glowny: rozmiar staly wzgledem danych, wiec mozna policzyc offsety sekcji
    primary_len = len(fstr(mount)) + 4 + 8 + 4 + 36 + 4 + 36 + 4 + len(encoded) + 4
    idx_off = len(out); phi_off = idx_off + primary_len; fdi_off = phi_off + len(phi)
    primary = fstr(mount) + struct.pack("<iQ", len(files), seed)
    primary += struct.pack("<i", 1) + struct.pack("<qq", phi_off, len(phi)) + hashlib.sha1(phi).digest()
    primary += struct.pack("<i", 1) + struct.pack("<qq", fdi_off, len(fdi)) + hashlib.sha1(fdi).digest()
    primary += struct.pack("<i", len(encoded)) + encoded + struct.pack("<i", 0)
    assert len(primary) == primary_len
    out += primary + phi + fdi
    footer = b"\0" * 16 + b"\0" + struct.pack("<Ii", MAGIC, VERSION) + struct.pack("<qq", idx_off, len(primary)) + hashlib.sha1(primary).digest() + b"\0" * 160
    assert len(footer) == 221
    out += footer
    open(out_path, "wb").write(out)
    return len(out)

def check(pak):
    f = open(pak, "rb"); f.seek(0, 2); size = f.tell(); f.seek(size - 221); foot = f.read(221)
    assert struct.unpack_from("<I", foot, 17)[0] == MAGIC
    idx_off, idx_size = struct.unpack_from("<qq", foot, 25); f.seek(idx_off); idx = f.read(idx_size)
    n = struct.unpack_from("<i", idx, 0)[0]; o = 4 + n; cnt = struct.unpack_from("<i", idx, o)[0]; o += 4
    seed = struct.unpack_from("<Q", idx, o)[0]; o += 8; o += 4; ph_off, ph_size = struct.unpack_from("<qq", idx, o); o += 36; o += 4
    fd_off, fd_size = struct.unpack_from("<qq", idx, o)
    f.seek(ph_off); ph = f.read(ph_size); nh = struct.unpack_from("<i", ph, 0)[0]
    hashes = {struct.unpack_from("<Qi", ph, 4 + 12 * i)[0] for i in range(nh)}
    f.seek(fd_off); d = f.read(fd_size); q = 4; nd = struct.unpack_from("<i", d, 0)[0]; ok = bad = 0
    def rs(b, o):
        n = struct.unpack_from("<i", b, o)[0]; return b[o + 4:o + 4 + n - 1].decode(), o + 4 + n
    for _ in range(nd):
        dn, q = rs(d, q); nf = struct.unpack_from("<i", d, q)[0]; q += 4
        for _ in range(nf):
            fn, q = rs(d, q); q += 4
            full = (dn if dn != "/" else "") + fn
            if path_hash(full, seed) in hashes: ok += 1
            else: bad += 1
    print(f"seed={seed:#x} entries={cnt} hash ok={ok} bad={bad}")

if __name__ == "__main__":
    if sys.argv[1] == "--check": check(sys.argv[2]); sys.exit()
    out, src = sys.argv[1], sys.argv[2]; mount = sys.argv[3] if len(sys.argv) > 3 else "../../../"
    files = []
    for root, _, names in os.walk(src):
        for nme in names:
            p = os.path.join(root, nme); rel = os.path.relpath(p, src).replace(os.sep, "/")
            files.append((rel, open(p, "rb").read()))
    print("written", build(out, files, mount), "bytes,", len(files), "files")
