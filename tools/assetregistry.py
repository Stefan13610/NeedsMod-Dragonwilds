# AssetRegistry.bin (UE5, FixedTags+) - odczyt, zapis identyczny bajt w bajt, dopisywanie assetow (klon wpisu).
# Wzor: retoc/src/asset_registry.rs. Nazwy FName zachowuja kolejnosc oryginalu (nowe sa doklejane), a ogon pliku
# (sekcja zaleznosci + package data) jest kopiowany bez zmian, wiec indeksy nazw w nim pozostaja prawdziwe.
import struct, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cityhash64 import fname_hash

FNAME_HASH_ALGORITHM_ID = 0xC1640000
MAGIC_START, MAGIC_END = 0x12345679, 0x87654321
TAG_ANSI, TAG_WIDE, TAG_NBL_NAME, TAG_NAME, TAG_NBL_EXPORT, TAG_EXPORT, TAG_TEXT = range(7)
V_FIXED_TAGS, V_CLASS_PATHS, V_ADDED_HEADER, V_UTF8_TEXT = 8, 14, 16, 19

class R:
    def __init__(self, b): self.b, self.o = b, 0
    def u8(self): v = self.b[self.o]; self.o += 1; return v
    def u16(self): v = struct.unpack_from("<H", self.b, self.o)[0]; self.o += 2; return v
    def i16be(self): v = struct.unpack_from(">h", self.b, self.o)[0]; self.o += 2; return v
    def u32(self): v = struct.unpack_from("<I", self.b, self.o)[0]; self.o += 4; return v
    def u64(self): v = struct.unpack_from("<Q", self.b, self.o)[0]; self.o += 8; return v
    def raw(self, n): v = self.b[self.o:self.o + n]; self.o += n; return v
    def fstring(self):
        n = struct.unpack_from("<i", self.b, self.o)[0]; self.o += 4
        if n < 0: s = self.raw(-2 * n).decode("utf-16-le")[:-1]
        else: s = self.raw(n).decode("utf-8", errors="replace")[:-1] if n else ""
        return s

class W:
    def __init__(self): self.parts = []
    def u8(self, v): self.parts.append(struct.pack("<B", v))
    def u16(self, v): self.parts.append(struct.pack("<H", v))
    def u32(self, v): self.parts.append(struct.pack("<I", v))
    def u64(self, v): self.parts.append(struct.pack("<Q", v))
    def raw(self, b): self.parts.append(bytes(b))
    def fstring(self, s):
        if s == "": self.u32(0); return
        if s.isascii(): b = s.encode("ascii") + b"\0"; self.parts.append(struct.pack("<i", len(b)) + b)
        else: b = (s + "\0").encode("utf-16-le"); self.parts.append(struct.pack("<i", -(len(b) // 2)) + b)
    def bytes(self): return b"".join(self.parts)

def split_number(name):
    base, _, num = name.rpartition("_")
    if _ and num.isdigit() and str(int(num)) == num: return base, int(num) + 1
    return name, 0

class NameMap:
    """Nazwy z FNameBatch + ich hashe (oryginalne zachowane; nowe liczone CityHash64)."""
    def __init__(self, names, hashes):
        self.names, self.hashes = list(names), list(hashes)
        self.index = {n: i for i, n in enumerate(self.names)}
    def get(self, name):
        if name not in self.index:
            self.index[name] = len(self.names); self.names.append(name); self.hashes.append(fname_hash(name))
        return self.index[name]

def read_name_batch(r):
    num = r.u32()
    if num == 0: return NameMap([], [])
    r.u32(); r.u64()
    hashes = [r.u64() for _ in range(num)]
    lens = [r.i16be() for _ in range(num)]
    names = []
    for l in lens:
        if l < 0: names.append(r.raw(-2 * l).decode("utf-16-le"))
        else: names.append(r.raw(l).decode("ascii"))
    return NameMap(names, hashes)

def write_name_batch(w, nm):
    w.u32(len(nm.names))
    if not nm.names: return
    w.u32(sum(len(n) if n.isascii() else 2 * len(n) for n in nm.names))
    w.u64(FNAME_HASH_ALGORITHM_ID)
    for h in nm.hashes: w.u64(h)
    for n in nm.names: w.raw(struct.pack(">h", len(n) if n.isascii() else len(n) - 32768))
    for n in nm.names: w.raw(n.encode("ascii") if n.isascii() else n.encode("utf-16-le"))

def read_fname(r, nm):
    n = r.u32(); idx = n & 0x7FFFFFFF
    name = nm.names[idx]
    if n & 0x80000000: return f"{name}_{r.u32() - 1}"
    return name

def write_fname(w, nm, value):
    base, num = split_number(value)
    idx = nm.get(base)
    if num: w.u32(idx | 0x80000000); w.u32(num)
    else: w.u32(idx)

class Registry:
    def parse(self, data):
        r = R(data)
        self.guid = r.raw(16); self.version = r.u32()
        assert self.version >= V_FIXED_TAGS, "stary format rejestru"
        self.header = r.u32() if self.version >= V_ADDED_HEADER else None  # bool jako u32
        self.nm = read_name_batch(r)
        # --- Store
        assert r.u32() == MAGIC_START
        c = [r.u32() for _ in range(11)]
        nbl_names_c, names_c, nbl_exp_c, exp_c, texts_c, ansi_c, wide_c, _ab, _wb, nbl_pairs_c, pairs_c = c
        self.pair_count = pairs_c
        r.u32()  # text bytes
        self.texts = []
        for _ in range(texts_c):
            n = r.u32()
            if self.version >= V_UTF8_TEXT: self.texts.append(r.raw(n))
            else: self.texts.append(r.raw(n - 1)); r.u8()
        self.nbl_names = [read_fname(r, self.nm) for _ in range(nbl_names_c)]
        self.names = [read_fname(r, self.nm) for _ in range(names_c)]
        def exp():
            if self.version >= V_CLASS_PATHS: cls = (read_fname(r, self.nm), read_fname(r, self.nm))
            else: cls = (read_fname(r, self.nm),)
            return (cls, read_fname(r, self.nm), read_fname(r, self.nm))
        self.nbl_exports = [exp() for _ in range(nbl_exp_c)]
        self.exports = [exp() for _ in range(exp_c)]
        r.raw(4 * ansi_c); r.raw(4 * wide_c)  # offset tables (odtwarzane przy zapisie)
        self.ansi = []
        for _ in range(ansi_c):
            e = data.index(b"\0", r.o); self.ansi.append(data[r.o:e]); r.o = e + 1
        self.wide = []
        for _ in range(wide_c):
            chars = []
            while True:
                ch = r.u16()
                if ch == 0: break
                chars.append(ch)
            self.wide.append(chars)
        self.pairs = []
        for _ in range(nbl_pairs_c):
            name_idx = r.u32(); packed = r.u32()
            self.pairs.append((name_idx, packed & 7, packed >> 3))
        assert pairs_c == 0, "pary z numerowanymi kluczami - nieobslugiwane"
        assert r.u32() == MAGIC_END
        # --- assets
        n = r.u32(); self.assets = []
        for _ in range(n):
            a = {}
            a["object_path"] = read_fname(r, self.nm); a["package_path"] = read_fname(r, self.nm)
            a["asset_class"] = read_fname(r, self.nm); a["package_name"] = read_fname(r, self.nm)
            a["asset_name"] = read_fname(r, self.nm)
            a["tags"] = r.u64()
            bc = r.u32(); bundles = []
            for _ in range(bc):
                bname = read_fname(r, self.nm); pc = r.u32(); paths = []
                for _ in range(pc): paths.append((read_fname(r, self.nm), read_fname(r, self.nm), r.fstring()))
                bundles.append((bname, paths))
            a["bundles"] = bundles
            cc = r.u32(); a["chunk_ids"] = [r.u32() for _ in range(cc)]
            a["flags"] = r.u32()
            self.assets.append(a)
        self.tail = data[r.o:]
        return self

    def serialize(self):
        w = W(); w.raw(self.guid); w.u32(self.version)
        if self.header is not None: w.u32(self.header)
        # Store (nazwy) najpierw do tymczasowego bufora, bo nazwy moga sie dopisac - a name batch idzie przed store.
        sw = W(); sw.u32(MAGIC_START)
        for v in (len(self.nbl_names), len(self.names), len(self.nbl_exports), len(self.exports), len(self.texts), len(self.ansi), len(self.wide)):
            sw.u32(v)
        sw.u32(sum(len(a) + 1 for a in self.ansi)); sw.u32(sum(len(x) + 1 for x in self.wide))
        sw.u32(len(self.pairs)); sw.u32(self.pair_count)
        if self.version >= V_UTF8_TEXT:
            sw.u32(sum(len(t) + 4 for t in self.texts))
            for t in self.texts: sw.u32(len(t)); sw.raw(t)
        else:
            sw.u32(sum(len(t) + 5 for t in self.texts))
            for t in self.texts: sw.u32(len(t) + 1); sw.raw(t); sw.u8(0)
        for n in self.nbl_names: write_fname(sw, self.nm, n)
        for n in self.names: write_fname(sw, self.nm, n)
        for group in (self.nbl_exports, self.exports):
            for cls, op, pp in group:
                for part in cls: write_fname(sw, self.nm, part)
                write_fname(sw, self.nm, op); write_fname(sw, self.nm, pp)
        off = 0
        for a in self.ansi: sw.u32(off); off += len(a) + 1
        off = 0
        for x in self.wide: sw.u32(off); off += len(x) + 1
        for a in self.ansi: sw.raw(a); sw.u8(0)
        for x in self.wide:
            for ch in x: sw.u16(ch)
            sw.u16(0)
        for name_idx, typ, idx in self.pairs: sw.u32(name_idx); sw.u32(typ | (idx << 3))
        sw.u32(MAGIC_END)
        aw = W(); aw.u32(len(self.assets))
        for a in self.assets:
            for k in ("object_path", "package_path", "asset_class", "package_name", "asset_name"): write_fname(aw, self.nm, a[k])
            aw.u64(a["tags"]); aw.u32(len(a["bundles"]))
            for bname, paths in a["bundles"]:
                write_fname(aw, self.nm, bname); aw.u32(len(paths))
                for pn, an, sub in paths: write_fname(aw, self.nm, pn); write_fname(aw, self.nm, an); aw.fstring(sub)
            aw.u32(len(a["chunk_ids"]))
            for c in a["chunk_ids"]: aw.u32(c)
            aw.u32(a["flags"])
        write_name_batch(w, self.nm)
        w.raw(sw.bytes()); w.raw(aw.bytes()); w.raw(self.tail)
        return w.bytes()

    # ---- odczyt tagow assetu
    def asset_tags(self, a):
        h = a["tags"]; num = (h >> 32) & 0xFFFF; begin = h & 0xFFFFFFFF
        out = []
        for name_idx, typ, idx in self.pairs[begin:begin + num]:
            key = self.nm.names[name_idx]
            if typ == TAG_ANSI: val = self.ansi[idx].decode("utf-8", errors="replace")
            elif typ == TAG_WIDE: val = "".join(chr(c) for c in self.wide[idx])
            elif typ == TAG_NBL_NAME: val = self.nbl_names[idx]
            elif typ == TAG_NAME: val = self.names[idx]
            elif typ == TAG_TEXT: val = self.texts[idx]
            else: val = (self.nbl_exports if typ == TAG_NBL_EXPORT else self.exports)[idx]
            out.append((key, typ, val))
        return out

    def find(self, package_name, asset_name=None):
        for a in self.assets:
            if a["package_name"] == package_name and (asset_name is None or a["asset_name"] == asset_name): return a
        return None

    def add_value(self, typ, val):
        if typ == TAG_ANSI: self.ansi.append(val.encode("utf-8")); return len(self.ansi) - 1
        if typ == TAG_NBL_NAME: self.nbl_names.append(val); return len(self.nbl_names) - 1
        if typ == TAG_NAME: self.names.append(val); return len(self.names) - 1
        if typ == TAG_WIDE: self.wide.append([ord(c) for c in val]); return len(self.wide) - 1
        if typ == TAG_NBL_EXPORT: self.nbl_exports.append(val); return len(self.nbl_exports) - 1
        if typ == TAG_EXPORT: self.exports.append(val); return len(self.exports) - 1
        raise ValueError("typ tagu nieobslugiwany przy dopisywaniu: %d" % typ)

    def clone_asset(self, src_package, new_package, overrides, src_asset_name=None, new_asset_name=None):
        """Dopisuje kopie wpisu `src_package` pod nowa nazwa pakietu; `overrides` = {tag: wartosc}."""
        src = self.find(src_package, src_asset_name); assert src, "brak wpisu: " + src_package
        new_name = new_asset_name or new_package.rsplit("/", 1)[1]
        a = dict(src); a["package_name"] = new_package; a["asset_name"] = new_name; a["object_path"] = new_package.rsplit("/", 1)[0]
        a["bundles"] = list(src["bundles"]); a["chunk_ids"] = list(src["chunk_ids"])
        begin = len(self.pairs); n = 0
        for key, typ, val in self.asset_tags(src):
            if key in overrides: val = overrides[key](val) if callable(overrides[key]) else overrides[key]
            if key == "PrimaryAssetName": val = new_name
            self.pairs.append((self.nm.get(key), typ, self.add_value(typ, val))); n += 1
        a["tags"] = (1 << 63) | (n << 32) | begin
        self.assets.append(a)
        return a

def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("registry"); ap.add_argument("--check", action="store_true", help="round-trip + hashe")
    ap.add_argument("--show", help="pokaz wpis pakietu")
    ap.add_argument("--clone", nargs=2, metavar=("SRC_PACKAGE", "NEW_PACKAGE"))
    ap.add_argument("--set", action="append", default=[], metavar="TAG=VAL")
    ap.add_argument("--out")
    args = ap.parse_args()
    data = open(args.registry, "rb").read()
    reg = Registry().parse(data)
    print(f"version={reg.version} names={len(reg.nm.names)} assets={len(reg.assets)} pairs={len(reg.pairs)} tail={len(reg.tail)} B")
    if args.check:
        bad = sum(1 for n, h in zip(reg.nm.names, reg.nm.hashes) if fname_hash(n) != h)
        print("hash mismatches:", bad, "/", len(reg.nm.names))
        out = reg.serialize()
        print("round-trip identical:", out == data, len(out), len(data))
        if out != data:
            i = next(i for i in range(min(len(out), len(data))) if out[i] != data[i]); print("first diff at", i)
    if args.show:
        a = reg.find(args.show); print(a); [print("  ", t) for t in reg.asset_tags(a)]
    if args.clone:
        ov = dict(s.split("=", 1) for s in args.set)
        a = reg.clone_asset(args.clone[0], args.clone[1], ov)
        print("added:", a["package_name"]); [print("  ", t) for t in reg.asset_tags(a)]
    if args.out:
        open(args.out, "wb").write(reg.serialize()); print("written", args.out)

if __name__ == "__main__": main()
