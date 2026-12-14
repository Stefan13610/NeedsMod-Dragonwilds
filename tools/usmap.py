# Parser .usmap (UnrealMappingsDumper, port w UE4SS). Daje schemat wlasciwosci klas/struktur w kolejnosci
# indeksow uzywanych przez unversioned property serialization (indeks = pozycja w lancuchu super -> klasa).
import struct, sys, zlib

TYPES = ["ByteProperty","BoolProperty","IntProperty","FloatProperty","ObjectProperty","NameProperty","DelegateProperty",
 "DoubleProperty","ArrayProperty","StructProperty","StrProperty","TextProperty","InterfaceProperty","MulticastDelegateProperty",
 "WeakObjectProperty","LazyObjectProperty","AssetObjectProperty","SoftObjectProperty","UInt64Property","UInt32Property",
 "UInt16Property","Int64Property","Int16Property","Int8Property","MapProperty","SetProperty","EnumProperty","FieldPathProperty",
 "OptionalProperty","Utf8StrProperty","AnsiStrProperty"]

class R:
    def __init__(s, b): s.b, s.o = b, 0
    def u8(s): v = s.b[s.o]; s.o += 1; return v
    def u16(s): v = struct.unpack_from("<H", s.b, s.o)[0]; s.o += 2; return v
    def u32(s): v = struct.unpack_from("<I", s.b, s.o)[0]; s.o += 4; return v
    def i32(s): v = struct.unpack_from("<i", s.b, s.o)[0]; s.o += 4; return v

class Usmap:
    def __init__(self, path):
        b = open(path, "rb").read(); r = R(b)
        assert r.u16() == 0x30C4, "zly magic usmap"
        self.version = r.u8()
        if self.version >= 1:
            if r.i32():  # bHasVersioning
                r.i32(); r.i32(); n = r.i32(); r.o += 20 * n; r.u32()
        comp = r.u8(); csize = r.u32(); dsize = r.u32()
        data = b[r.o:r.o + csize]
        if comp == 0: pass
        elif comp == 3:
            import zstandard; data = zstandard.ZstdDecompressor().decompress(data, max_output_size=dsize)
        else: raise SystemExit(f"kompresja usmap {comp} nieobslugiwana (0=none,1=oodle,2=brotli,3=zstd)")
        assert len(data) == dsize
        r = R(data)
        self.names = []
        for _ in range(r.u32()):
            n = r.u16() if self.version >= 4 else r.u8()   # dump UE4SS v4: dlugosc nazwy u16
            self.names.append(data[r.o:r.o + n].decode("utf-8", "replace")); r.o += n
        self.enums = {}
        for _ in range(r.u32()):
            nm = self.names[r.u32()]; cnt = r.u16() if self.version >= 3 else r.u8()
            if self.version >= 4:   # v4: (wartosc i64, nazwa)
                members = []
                for _ in range(cnt):
                    val = struct.unpack_from("<q", data, r.o)[0]; r.o += 8; members.append((val, self.names[r.u32()]))
                self.enums[nm] = members
            else:
                self.enums[nm] = [self.names[r.u32()] for _ in range(cnt)]
        self.structs = {}
        def ptype(r):
            t = TYPES[r.u8()]
            if t == "EnumProperty": inner = ptype(r); return (t, self.names[r.u32()], inner)
            if t == "StructProperty": return (t, self.names[r.u32()])
            if t in ("ArrayProperty", "SetProperty", "OptionalProperty"): return (t, ptype(r))
            if t == "MapProperty": k = ptype(r); v = ptype(r); return (t, k, v)
            return (t,)
        for _ in range(r.u32()):
            nm = self.names[r.u32()]; sup = r.u32(); sup = None if sup == 0xFFFFFFFF else self.names[sup]
            pcount = r.u16(); scount = r.u16(); props = []
            for _ in range(scount):
                idx = r.u16(); dim = r.u8(); pn = self.names[r.u32()]; props.append((idx, dim, pn, ptype(r)))
            self.structs[nm] = {"super": sup, "count": pcount, "props": props}
        self.trailing = len(data) - r.o

    def chain(self, name):
        out = []
        while name: out.append(name); name = self.structs[name]["super"]
        return out[::-1]

    def schema(self, name):
        """Lista (globalny_indeks, nazwa_struktury, nazwa_wlasciwosci, typ, dim) w kolejnosci unversioned."""
        res = []; base = 0
        for s in self.chain(name):
            st = self.structs[s]
            for idx, dim, pn, pt in st["props"]:
                for d in range(dim): res.append((base + idx + d, s, pn if dim == 1 else f"{pn}[{d}]", pt))
            base += st["count"]
        return sorted(res)

def parse_fragments(b, o=0):
    """Naglowek unversioned: lista (skip, valueNum, hasZeros); zwraca (fragmenty, offset_za_naglowkiem)."""
    frags = []
    while True:
        f = struct.unpack_from("<H", b, o)[0]; o += 2
        frags.append((f & 0x7F, f >> 9, bool(f & 0x80)))
        if f & 0x100: break
    return frags, o

def present(frags):
    """Indeksy obecnych wlasciwosci wg fragmentow."""
    idx = 0; out = []
    for skip, num, _ in frags:
        idx += skip
        for _ in range(num): out.append(idx); idx += 1
    return out

if __name__ == "__main__":
    u = Usmap(sys.argv[1]); print("usmap v%d names=%d enums=%d structs=%d trailing=%d" % (u.version, len(u.names), len(u.enums), len(u.structs), u.trailing))
    for cls in sys.argv[2:]:
        print("==", cls, "chain:", " -> ".join(u.chain(cls)))
        for g, s, pn, pt in u.schema(cls): print(f"  [{g}] {s}.{pn}: {pt}")
