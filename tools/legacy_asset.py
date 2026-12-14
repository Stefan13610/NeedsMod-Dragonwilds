# Minimalny parser/edytor legacy .uasset/.uexp (UE 5.6, cooked, unversioned) na potrzeby klonowania assetow.
# Wzor: retoc/src/legacy_asset.rs + zrzut bajtow BUILDPIECE_Interior_Stool. Obsluga: nazwy (zmiana dlugosci),
# eksporty (podmiana fragmentu danych z poprawka rozmiaru/offsetow), zapis.
import struct, sys, os

MAGIC = 0x9E2A83C1

class Asset:
    def __init__(self, uasset_path):
        self.path = uasset_path
        self.a = bytearray(open(uasset_path, "rb").read())
        self.e = bytearray(open(uasset_path[:-7] + ".uexp", "rb").read())
        self.parse()

    def u32(self, o): return struct.unpack_from("<I", self.a, o)[0]
    def i32(self, o): return struct.unpack_from("<i", self.a, o)[0]
    def i64(self, o): return struct.unpack_from("<q", self.a, o)[0]
    def fstr(self, o):
        n = self.i32(o)
        if n == 0: return "", 4
        if n < 0: return self.a[o + 4:o + 4 - 2 * n - 2].decode("utf-16-le"), 4 - 2 * n
        return self.a[o + 4:o + 4 + n - 1].decode("utf-8"), 4 + n

    def parse(self):
        o = 0
        assert self.u32(0) == MAGIC
        assert self.i32(4) == -9, "oczekiwano LEGACY_FILE_VERSION_UE5_6 (-9)"
        o = 8
        assert all(self.i32(o + 4 * i) == 0 for i in range(4)), "tylko pakiety unversioned"
        o += 16 + 20  # ue3/ue4/ue5/licensee + saved hash
        self.off_total_header = o; o += 4
        ncv = self.i32(o); o += 4 + 20 * ncv
        self.off_pkgname = o; self.pkgname, n = self.fstr(o); o += n
        self.flags = self.u32(o); o += 4
        assert self.flags & 0x80000000, "oczekiwano FilterEditorOnly"
        self.offset_fields = []
        def pair(name):
            nonlocal o
            setattr(self, name + "_count", self.i32(o)); setattr(self, name + "_off", self.i32(o + 4))
            self.offset_fields.append(o + 4); o += 8
        def off(name):
            nonlocal o
            setattr(self, name, self.i32(o)); self.offset_fields.append(o); o += 4
        pair("names"); pair("softpaths"); pair("gatherable"); pair("exports"); pair("imports")
        pair("cellexports"); pair("cellimports")
        off("metadata_off"); off("depends_off"); pair("softpkgrefs"); off("searchable_off"); off("thumbnail_off")
        ngen = self.i32(o); o += 4 + 8 * ngen
        for _ in range(2):  # FEngineVersion: u16 x3, u32 changelist, FString branch
            o += 10; _b, n = self.fstr(o); o += n
        assert self.u32(o) == 0 and self.i32(o + 4) == 0; o += 8  # compression flags, compressed chunks
        self.pkg_source = self.u32(o); o += 4
        assert self.i32(o) == 0; o += 4  # additional packages to cook
        off("assetregistry_off")
        self.off_bulkstart = o; self.bulkstart = self.i64(o); o += 8
        off("worldtile_off")
        nchunk = self.i32(o); o += 4 + 4 * nchunk
        pair("preload")
        self.off_names_from_export = o; self.names_from_export_count = self.i32(o); o += 4
        o += 8  # payload toc
        off("dataresource_off")
        self.summary_end = o
        assert self.names_off == o, (self.names_off, o)
        self.names = []; self.name_pos = []
        for _ in range(self.names_count):
            s, n = self.fstr(o); self.names.append(s); self.name_pos.append((o, n + 4)); o += n + 4
        self.names_end = o
        self.imports = []
        o = self.imports_off
        for _ in range(self.imports_count):
            cp, cpn, cn, cnn, outer, on, onn, opt = struct.unpack_from("<IIIIiIIi", self.a, o)
            self.imports.append({"class_package": self.fname(cp, cpn), "class": self.fname(cn, cnn), "outer": outer, "name": self.fname(on, onn), "pos": o}); o += 32
        self.exports = []
        o = self.exports_off
        for _ in range(self.exports_count):
            cls, sup, tmpl, outer, ni, nn, fl = struct.unpack_from("<iiiiIII", self.a, o)
            self.exports.append({"class": cls, "super": sup, "template": tmpl, "outer": outer, "name": self.fname(ni, nn), "flags": fl,
                                 "size": self.i64(o + 28), "offset": self.i64(o + 36), "pos": o}); o += 96
        self.total_header = self.i32(self.off_total_header)
        assert self.total_header == len(self.a), (self.total_header, len(self.a))

    def fname(self, idx, num):
        n = self.names[idx] if idx < len(self.names) else f"<bad {idx}>"
        return n if num == 0 else f"{n}_{num - 1}"

    def ref(self, idx):
        if idx < 0: return "import:" + self.imports[-idx - 1]["name"]
        if idx > 0: return "export:" + self.exports[idx - 1]["name"]
        return "null"

    def export_span(self, i):
        e = self.exports[i]; s = e["offset"] - self.total_header
        return s, s + e["size"]

    # ---- edycje
    def _shift_after(self, pos, delta):
        for p in self.offset_fields:
            v = self.i32(p)
            if v > pos: struct.pack_into("<i", self.a, p, v + delta)
        for e in self.exports:
            if e["offset"] > pos: struct.pack_into("<q", self.a, e["pos"] + 36, e["offset"] + delta)
        struct.pack_into("<q", self.a, self.off_bulkstart, self.i64(self.off_bulkstart) + delta)

    def _replace_header_bytes(self, pos, old_len, blob):
        self._shift_after(pos, len(blob) - old_len)  # najpierw offsety (pola summary moga lezec za pos)
        self.a[pos:pos + old_len] = blob
        struct.pack_into("<i", self.a, self.off_total_header, len(self.a))
        self.parse()

    def set_name(self, idx, new):
        pos, n = self.name_pos[idx]
        b = (new.encode("ascii") + b"\0") if new.isascii() else (new + "\0").encode("utf-16-le")
        hdr = struct.pack("<i", len(b) if new.isascii() else -(len(b) // 2))
        self._replace_header_bytes(pos, n, hdr + b + b"\0\0\0\0")  # hashe nazw = 0 (jak retoc)

    def set_pkgname(self, new):
        pos = self.off_pkgname; _, n = self.fstr(pos)
        b = new.encode("ascii") + b"\0"
        self._replace_header_bytes(pos, n, struct.pack("<i", len(b)) + b)

    def rename(self, old, new):
        """Zamienia podciag `old` na `new` w nazwie pakietu i w kazdej nazwie z mapy nazw."""
        hits = 0
        for i in range(len(self.names)):
            if old in self.names[i]: self.set_name(i, self.names[i].replace(old, new)); hits += 1
        if old in self.pkgname: self.set_pkgname(self.pkgname.replace(old, new)); hits += 1
        return hits

    def insert_export_names(self, new_names):
        """Wstawia nazwy tuz za nazwami uzywanymi przez dane eksportow (retoc kopiuje do zen tylko te pierwsze
        names_from_export_count nazw) i przesuwa indeksy FName w tabelach importow/eksportow. Zwraca indeksy."""
        k = self.names_from_export_count; n = len(new_names)
        for im in self.imports:
            for fld in (0, 8, 20):
                idx = self.u32(im["pos"] + fld)
                if idx >= k: struct.pack_into("<I", self.a, im["pos"] + fld, idx + n)
        for e in self.exports:
            idx = self.u32(e["pos"] + 16)
            if idx >= k: struct.pack_into("<I", self.a, e["pos"] + 16, idx + n)
        struct.pack_into("<i", self.a, self.off_names_from_export, k + n)
        # count nazw w summary: pole tuz przed names_off (pair("names") -> count na names_off_field - 4)
        cnt_pos = self.offset_fields[0] - 4; struct.pack_into("<i", self.a, cnt_pos, self.names_count + n)
        pos = self.name_pos[k][0] if k < len(self.name_pos) else self.names_end
        blob = b"".join(fstring_bytes(s) + b"\0\0\0\0" for s in new_names)
        self._replace_header_bytes(pos, 0, blob)
        return list(range(k, k + n))

    def replace_export_bytes(self, i, start_in_export, old_len, new_bytes):
        e = self.exports[i]; s = e["offset"] - self.total_header + start_in_export
        self.e[s:s + old_len] = new_bytes; delta = len(new_bytes) - old_len
        struct.pack_into("<q", self.a, e["pos"] + 28, e["size"] + delta)
        for e2 in self.exports:
            if e2["offset"] > e["offset"]: struct.pack_into("<q", self.a, e2["pos"] + 36, e2["offset"] + delta)
        struct.pack_into("<q", self.a, self.off_bulkstart, self.i64(self.off_bulkstart) + delta)
        self.parse()

    def save(self, uasset_path):
        os.makedirs(os.path.dirname(uasset_path) or ".", exist_ok=True)
        open(uasset_path, "wb").write(self.a); open(uasset_path[:-7] + ".uexp", "wb").write(self.e)

    def dump(self):
        print("package:", self.pkgname, "flags=%08x" % self.flags, "header=%d uexp=%d bulkstart=%d" % (len(self.a), len(self.e), self.bulkstart))
        for i, n in enumerate(self.names): print(f"  name[{i}] {n}")
        for i, im in enumerate(self.imports): print(f"  import[{-(i + 1)}] {im['class_package']}.{im['class']} outer={im['outer']} {im['name']}")
        for i, e in enumerate(self.exports): print(f"  export[{i + 1}] {e['name']} class={self.ref(e['class'])} outer={e['outer']} size={e['size']} uexp+{e['offset'] - self.total_header}")

def fstring_bytes(s):
    if s == "": return b"\0\0\0\0"
    if s.isascii(): b = s.encode("ascii") + b"\0"; return struct.pack("<i", len(b)) + b
    b = (s + "\0").encode("utf-16-le"); return struct.pack("<i", -(len(b) // 2)) + b

if __name__ == "__main__":
    Asset(sys.argv[1]).dump()
