# Odczyt pojedynczego pliku z legacy .pak v11 (UE5, bez szyfrowania; obsluga tylko wpisow bez kompresji).
# Uzycie: pakread.py <pak> <sciezka_w_paku np. RSDragonwilds/AssetRegistry.bin> <plik_wyjsciowy>   |  pakread.py <pak> --list [filtr]
import struct, sys, os
MAGIC = 0x5A6F12E1

def read_index(pak):
    f = open(pak, "rb"); f.seek(0, 2); size = f.tell(); f.seek(size - 221); foot = f.read(221)
    assert struct.unpack_from("<I", foot, 17)[0] == MAGIC and struct.unpack_from("<i", foot, 21)[0] == 11, "nie pak v11"
    idx_off, idx_size = struct.unpack_from("<qq", foot, 25); f.seek(idx_off); idx = f.read(idx_size)
    n = struct.unpack_from("<i", idx, 0)[0]; mount = idx[4:4 + n - 1].decode(); o = 4 + n
    cnt = struct.unpack_from("<i", idx, o)[0]; o += 4; o += 8 + 4   # seed, has path hash index
    o += 16 + 20; o += 4; fd_off, fd_size = struct.unpack_from("<qq", idx, o); o += 16 + 20
    ne = struct.unpack_from("<i", idx, o)[0]; o += 4; enc = idx[o:o + ne]
    f.seek(fd_off); d = f.read(fd_size); q = 4; nd = struct.unpack_from("<i", d, 0)[0]; files = {}
    def rs(b, o):
        n = struct.unpack_from("<i", b, o)[0]; return b[o + 4:o + 4 + n - 1].decode(), o + 4 + n
    for _ in range(nd):
        dn, q = rs(d, q); nf = struct.unpack_from("<i", d, q)[0]; q += 4
        for _ in range(nf):
            fn, q = rs(d, q); eo = struct.unpack_from("<i", d, q)[0]; q += 4
            files[(dn if dn != "/" else "") + fn] = eo
    return f, mount, files, enc

def decode_entry(enc, eo):
    flags = struct.unpack_from("<I", enc, eo)[0]; o = eo + 4
    comp = (flags >> 23) & 0x3F; off32 = flags & (1 << 31); size32 = flags & (1 << 30)
    assert comp == 0, "wpis skompresowany - nieobslugiwany"
    offset = struct.unpack_from("<I" if off32 else "<q", enc, o)[0]; o += 4 if off32 else 8
    size = struct.unpack_from("<I" if size32 else "<q", enc, o)[0]
    return offset, size

def extract(pak, inner, out):
    f, mount, files, enc = read_index(pak)
    assert inner in files, "brak w paku: " + inner
    offset, size = decode_entry(enc, files[inner])
    f.seek(offset); hdr = f.read(53)   # lokalny FPakEntry v11 bez kompresji: 8+8+8+4+20+1+4
    assert struct.unpack_from("<q", hdr, 8)[0] == size and struct.unpack_from("<q", hdr, 16)[0] == size, "naglowek wpisu nie pasuje"
    data = f.read(size); os.makedirs(os.path.dirname(out) or ".", exist_ok=True); open(out, "wb").write(data)
    return size

if __name__ == "__main__":
    if sys.argv[2] == "--list":
        f, mount, files, enc = read_index(sys.argv[1]); flt = sys.argv[3] if len(sys.argv) > 3 else ""
        print("mount", mount, "plikow", len(files))
        for k in sorted(files):
            if flt.lower() in k.lower(): print(" ", k, decode_entry(enc, files[k]))
    else:
        print(extract(sys.argv[1], sys.argv[2], sys.argv[3]), "B")
