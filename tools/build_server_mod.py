# Buduje pak NeedsMod (klient i serwer): klon stolka -> BUILDPIECE_Toaleta, wpis w katalogu menu budowania,
# scalony AssetRegistry.bin (osobno dla rejestru klienta i serwera). Wynik: work/mod_build/ (legacy assety),
# work/mod_build_pak/ (rejestr klienta), work/mod_build_pak_server/ (rejestr serwera); potem retoc to-zen + pakwrite.
import sys, os, struct, shutil
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from legacy_asset import Asset, fstring_bytes
from assetregistry import Registry

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEGACY = os.path.join(ROOT, "work", "legacy", "RSDragonwilds", "Content")
BUILD = os.path.join(ROOT, "work", "mod_build", "RSDragonwilds", "Content")
BUILD_PAK = os.path.join(ROOT, "work", "mod_build_pak", "RSDragonwilds")            # rejestr klienta
BUILD_PAK_SERVER = os.path.join(ROOT, "work", "mod_build_pak_server", "RSDragonwilds")  # rejestr serwera Linux (z FTP)
BUILD_PAK_SERVER_WIN = os.path.join(ROOT, "work", "mod_build_pak_server_win", "RSDragonwilds")  # rejestr lokalnego serwera Windows
SERVER_WIN_REGISTRY = os.path.join(ROOT, "work", "server_win_pak", "RSDragonwilds", "AssetRegistry.bin")  # z pakread.py (D:\DragonwildsServer)

SRC_PKG = "/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Interior_Stool"
NEW_PKG = "/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Toaleta"  # musi lezec w DataPaths BuildingPieceSubsystem
NEW_NAME = NEW_PKG.rsplit("/", 1)[1]
DISPLAY = "Toaleta"
DESCRIPTION = "Miejsce, gdzie mozna sobie ulzyc. Usiadz, by oproznic pecherz."
# Stale identyfikatory: zmiana po wydaniu = utrata postawionych toalet w zapisach / rozjazd klient-serwer.
PERSISTENCE_ID = "NeedsModToaleta0000001"          # 22 znaki jak oryginal
KEY_DISPLAY = "4E45454453004D4F44544F494C455401"    # 32 hex (nowe klucze -> brak lokalizacji -> tekst zrodlowy)
KEY_DESC = "4E45454453004D4F44544F494C455402"
INTERNAL = "buildpiece_toaleta"

# --- czar "Przywolaj toalete" = klon Summon Shelter (dane czaru + aktor namiotu; wyglad v1 bez zmian)
SPELL_SRC_DIR = "/Game/Gameplay/UtilityMagic/PerkSpells/SummonShelter"
SPELL_DIR = "/Game/Gameplay/UtilityMagic/PerkSpells/NeedsMod"       # musi lezec w DataPaths UtilitySpellDataSubsystem
SPELL_SRC = SPELL_SRC_DIR + "/USD_SummonShelter"; SPELL_PKG = SPELL_DIR + "/USD_Toaleta"
ACTOR_SRC = SPELL_SRC_DIR + "/BP_Magic_SummonShelter"; ACTOR_PKG = SPELL_DIR + "/BP_Magic_Toaleta"
VIS_SRC = SPELL_SRC_DIR + "/BP_SpellPlacementVisualizer_SummonShelter"; VIS_PKG = SPELL_DIR + "/BP_SpellPlacementVisualizer_Toaleta"
SPELL_DISPLAY = "Przywolaj toalete"
SPELL_KEY = "4E45454453004D4F44544F494C455403"
SPELL_PERSISTENCE_ID = "NeedsModSpellToaleta01"   # 22 znaki
SPELL_INTERNAL = "spell_toaleta"
SPELL_RUNE_COST = 5                               # oryginal: 10 astral + 10 earth

# --- wyglad: otwarta beczka (siatka gry, jest u klienta i na serwerze - plugin DowdunReach) zamiast stolka / namiotu
BARREL_PKG = "/DowdunReach/Art/Env/Props/Env_Props/Interior/SM_Garou_Barrel_Open"; BARREL_NAME = "SM_Garou_Barrel_Open"
BARREL_SCALE = 0.38                               # 139x164x169 cm * 0.38 = ~53x62x64 cm (stolek: 42x41x51)
STOOL_MESH_PKG = "/Game/Art/Env/Base_Building/Furniture/Cosiness/Stool/SM_Stool_01v1"; STOOL_MESH_NAME = "SM_Stool_01v1"
TENT_MESH_PKG = "/Game/Art/Env/Props/Gameplay_Props/Narrative_Stations/SM_Summon_Tent_01"; TENT_MESH_NAME = "SM_Summon_Tent_01"
BACTOR_SRC = "/Game/Gameplay/BaseBuilding/Actors/Props/Cosiness/BP_BaseBuilding_Chair_Stool"
BACTOR_PKG = "/Game/Gameplay/BaseBuilding/Actors/Props/Cosiness/BP_BaseBuilding_Toaleta"
DD_SRC = "/Game/Gameplay/BaseBuilding/Data/BuildingPieces_DerivedData/Furniture/Comfort/BUILDPIECE_Interior_Stool_DerivedData"
DD_PKG = "/Game/Gameplay/BaseBuilding/Data/BuildingPieces_DerivedData/Furniture/Comfort/BUILDPIECE_Toaleta_DerivedData"
# Ogon eksportu komponentu StaticMeshComponent (po wlasciwosciach unversioned): 20 B = guid-bool(4) + LODData(4) + 12 (stale).
SMC_TAIL = bytes(12) + b"\x01\x00\x00\x00" + bytes(4)

def rel(pkg): return pkg.replace("/Game/", "") + ".uasset"

def replace_fstring(asset, old, new, expect=1):
    """Podmienia FString o dokladnej tresci `old` (jedyne wystapienie w .uexp) w eksporcie, do ktorego nalezy."""
    ob = fstring_bytes(old); nb = fstring_bytes(new)
    e = bytes(asset.e); n = e.count(ob); assert n == expect, (old, n)
    pos = e.index(ob)
    for i in range(len(asset.exports)):
        s0, t0 = asset.export_span(i)
        if s0 <= pos < t0:
            asset.replace_export_bytes(i, pos - s0, len(ob), nb); return
    raise AssertionError("FString poza eksportami: " + old)

def build_piece():
    a = Asset(os.path.join(LEGACY, rel(SRC_PKG)))
    assert a.names[9] == "BUILDPIECE_Interior_Stool" and a.names[10] == SRC_PKG
    rename_paths(a, [("BUILDPIECE_Interior_Stool_DerivedData", DD_PKG.rsplit("/", 1)[1]),   # soft ref: DerivedData (nazwy 2 i 6)
                     ("BP_BaseBuilding_Chair_Stool", BACTOR_PKG.rsplit("/", 1)[1])])        # soft ref: BuildableActor (nazwy 1 i 4)
    a.set_name(9, NEW_NAME); a.set_name(10, NEW_PKG); a.set_pkgname(NEW_PKG)
    replace_fstring(a, "buildpiece_interior_chair_stool", INTERNAL)
    replace_fstring(a, "K7mX0k77vf-bDuWD2bEx6Q", PERSISTENCE_ID)
    replace_fstring(a, "A simple stool.", DESCRIPTION)
    replace_fstring(a, "FF331EA443E5AA8872C6C4A872BCEF2D", KEY_DESC)
    replace_fstring(a, "Stool", DISPLAY)
    replace_fstring(a, "D9EE805440325FD5762CAEB193722C2C", KEY_DISPLAY)
    out = os.path.join(BUILD, rel(NEW_PKG)); a.save(out)
    b = Asset(out); assert b.pkgname == NEW_PKG and b.exports[0]["name"] == NEW_NAME and b.exports[0]["size"] == len(b.e) - 4
    print("piece:", out, "header", len(b.a), "uexp", len(b.e))

def add_after_stool(src_pkg, export_index, expect_count, extra_check=None):
    """Wstawia soft-referencje toalety tuz za stolkiem w tablicy TSoftObjectPtr<UBuildingPieceData> danego eksportu."""
    a = Asset(os.path.join(LEGACY, rel(src_pkg)))
    pi, ai = a.names.index(SRC_PKG), a.names.index("BUILDPIECE_Interior_Stool")
    pat = struct.pack("<IIII", pi, 0, ai, 0) + b"\0\0\0\0"
    e = bytes(a.e); assert e.count(pat) == 1, src_pkg; pos = e.index(pat)
    s0, t0 = a.export_span(export_index); assert s0 <= pos < t0, "stolek poza oczekiwanym eksportem"
    def is_entry(o):
        p, pn, s, sn, sub = struct.unpack_from("<IIIII", e, o)
        return pn == 0 and sn == 0 and sub == 0 and p < a.names_count and s < a.names_count and a.names[p].startswith("/")
    q = pos
    while q - 20 >= s0 and is_entry(q - 20): q -= 20
    count_pos = q - 4; count = struct.unpack_from("<i", e, count_pos)[0]
    assert count == expect_count, (src_pkg, count)
    old_from_export = a.names_from_export_count
    npi, nai = a.insert_export_names([NEW_PKG, NEW_NAME])
    entry = struct.pack("<IIII", npi, 0, nai, 0) + b"\0\0\0\0"
    a.replace_export_bytes(export_index, pos + 20 - s0, 0, entry)
    a.replace_export_bytes(export_index, count_pos - s0, 4, struct.pack("<i", count + 1))
    out = os.path.join(BUILD, rel(src_pkg)); a.save(out)
    b = Asset(out)
    assert b.names[npi] == NEW_PKG and b.names[nai] == NEW_NAME and b.names_from_export_count == old_from_export + 2
    assert b.exports[-1]["offset"] - b.total_header + b.exports[-1]["size"] == len(b.e) - 4
    if extra_check: extra_check(b)
    print("patched:", src_pkg.rsplit("/", 1)[1], "names", b.names_count, "uexp", len(b.e))

def build_catalogue():
    add_after_stool("/Game/Gameplay/BaseBuilding_New/BuildingPieces/DA_BuildPieceCatalogue_Default", 0, 14,
                    lambda b: b.imports[0]["name"] == "Default__BuildPieceCatalogue" or (_ for _ in ()).throw(AssertionError()))

def build_perk():
    # Stolek odblokowuje perk Construction "Creature Comforts" (modul SkillPerkModule_BuildingPieces, eksport 2).
    add_after_stool("/Game/Gameplay/Character/Player/PerksV2/Construction/PerkV2_Construction_CreatureComforts", 1, 16,
                    lambda b: b.exports[1]["name"] == "SkillPerkModule_BuildingPieces_0" or (_ for _ in ()).throw(AssertionError()))

def rename_paths(a, pairs):
    for old, new in pairs:
        n = a.rename(old, new); assert n > 0, (old, "brak w nazwach")

def vec3(x, y, z): return struct.pack("<ddd", x, y, z)

def export_bytes(a, i):
    s0, t0 = a.export_span(i); return bytes(a.e[s0:t0])

def smc_check(a, i, name, header_len):
    """Kontrola, ze eksport i to komponent StaticMeshComponent o znanym naglowku i ogonie (20 B)."""
    e = a.exports[i]; b = export_bytes(a, i)
    assert e["name"] == name and b.endswith(SMC_TAIL), (name, b[-20:].hex())
    from usmap import parse_fragments
    frags, hdr = parse_fragments(b); assert hdr == header_len, (name, hdr)
    return b, frags

def set_tail_prop(a, i, from_end, old_len, new_bytes):
    """Podmienia bajty wlasciwosci liczac od konca eksportu (ogon 20 B + dalsze wlasciwosci)."""
    b = export_bytes(a, i); pos = len(b) - from_end
    a.replace_export_bytes(i, pos, old_len, new_bytes)

def build_building_actor():
    """BP_BaseBuilding_Toaleta = klon aktora stolka z siatka beczki, przeskalowana (Mesh: dopisana RelativeScale3D)."""
    a = Asset(os.path.join(LEGACY, rel(BACTOR_SRC)))
    rename_paths(a, [(BACTOR_SRC, BACTOR_PKG), ("BP_BaseBuilding_Chair_Stool", "BP_BaseBuilding_Toaleta"),
                     (STOOL_MESH_PKG, BARREL_PKG), (STOOL_MESH_NAME, BARREL_NAME)])
    i = 12; b, frags = smc_check(a, i, "Mesh", 6)
    assert frags == [(4, 1, False), (38, 1, False), (114, 1, False)] and len(b) == 42   # [4] StaticMesh, [43] OverrideMaterials, [158] AttachParent
    # naglowek: ostatni fragment (skip 114, 1 wartosc, last) -> (114, 1) + (skip 5, 1 wartosc, last) = [164] RelativeScale3D
    a.replace_export_bytes(i, 4, 2, struct.pack("<HH", 0x0272, 0x0305))
    set_tail_prop(a, i, 20, 0, vec3(BARREL_SCALE, BARREL_SCALE, BARREL_SCALE))
    out = os.path.join(BUILD, rel(BACTOR_PKG)); a.save(out)
    c = Asset(out); assert c.pkgname == BACTOR_PKG and c.exports[0]["name"] == "BP_BaseBuilding_Toaleta_C" and c.exports[12]["size"] == 68
    assert BARREL_NAME in c.names and BARREL_PKG in c.names and not any("Chair_Stool" in n for n in c.names)
    assert c.exports[-1]["offset"] - c.total_header + c.exports[-1]["size"] == len(c.e) - 4
    print("building actor:", BACTOR_PKG.rsplit("/", 1)[1], "Mesh export", c.exports[12]["size"], "B")

def build_derived_data():
    """DerivedData toalety = klon DerivedData stolka z siatka beczki (ISM; skala ISM na razie bez zmian)."""
    a = Asset(os.path.join(LEGACY, rel(DD_SRC)))
    rename_paths(a, [(DD_SRC, DD_PKG), ("BUILDPIECE_Interior_Stool_DerivedData", DD_PKG.rsplit("/", 1)[1]),
                     (STOOL_MESH_PKG, BARREL_PKG), (STOOL_MESH_NAME, BARREL_NAME)])
    out = os.path.join(BUILD, rel(DD_PKG)); a.save(out)
    c = Asset(out); assert c.pkgname == DD_PKG and c.exports[0]["name"] == DD_PKG.rsplit("/", 1)[1]
    assert not any("Interior_Stool" in n or "SM_Stool" in n for n in c.names)
    print("derived data:", DD_PKG.rsplit("/", 1)[1], "names", c.names_count)

def build_spell_actor():
    a = Asset(os.path.join(LEGACY, rel(ACTOR_SRC)))
    rename_paths(a, [(ACTOR_SRC, ACTOR_PKG), ("BP_Magic_SummonShelter", "BP_Magic_Toaleta"),
                     (TENT_MESH_PKG, BARREL_PKG), (TENT_MESH_NAME, BARREL_NAME)])
    S = BARREL_SCALE
    # StaticMeshTentBody (eksport 65): [4] StaticMesh (=beczka po zmianie nazw), [43] OverrideMaterials [M_SummonShelter_Tent] -> [null]
    # (material domyslny siatki), ..., [162] RelativeLocation, [164] RelativeScale3D -> S.
    i = 64; b, frags = smc_check(a, i, "StaticMeshTentBody_GEN_VARIABLE", 10)
    assert frags == [(4, 1, False), (38, 1, False), (97, 1, False), (20, 1, False), (1, 1, False)] and len(b) == 297
    mat = -([im["name"] for im in a.imports].index("M_SummonShelter_Tent") + 1)
    assert struct.unpack_from("<ii", b, 14) == (1, mat); a.replace_export_bytes(i, 18, 4, struct.pack("<i", 0))
    # Korpus jest dzieckiem StaticMeshCollisionOnly (skala rodzica 0.38 dziedziczona) -> korpus zostaje 1.0; test 14:00: 0.38*0.38=0.14.
    set_tail_prop(a, i, 20 + 24, 24, vec3(1.0, 1.0, 1.0))
    # StaticMeshCollisionOnly (eksport 64): ... [163] RelativeRotation, [170] bVisible -> wstaw [164] RelativeScale3D za rotacja
    i = 63; b, frags = smc_check(a, i, "StaticMeshCollisionOnly_GEN_VARIABLE", 12)
    assert frags == [(4, 1, False), (38, 1, False), (77, 1, True), (19, 1, False), (21, 1, False), (6, 1, False)] and len(b) == 166
    a.replace_export_bytes(i, 8, 4, struct.pack("<HH", 0x0415, 0x0305))   # (skip 21, 2 wartosci) + (skip 5, 1 wartosc, last)
    set_tail_prop(a, i, 20 + 1, 0, vec3(S, S, S))
    # Bedroll (eksport 61): [4] StaticMesh (mata do spania w namiocie) -> null, nie pasuje do beczki
    i = 60; b, frags = smc_check(a, i, "Bedroll_GEN_VARIABLE", 16)
    mat_mesh = -([im["name"] for im in a.imports].index("SM_Sleeping_Mat_01") + 1)
    assert struct.unpack_from("<i", b, 16)[0] == mat_mesh; a.replace_export_bytes(i, 16, 4, struct.pack("<i", 0))
    # InteractionCollider (eksport 63): bryla "spojrz, by uzyc" stala przed wejsciem namiotu -> na beczke
    i = 62; b, frags = smc_check(a, i, "InteractionCollider_GEN_VARIABLE", 10)
    assert frags == [(4, 1, False), (38, 1, False), (97, 1, False), (20, 3, False), (11, 1, False)] and len(b) == 277
    loc = struct.unpack_from("<ddd", b, len(b) - 20 - 1 - 72); assert abs(loc[1] - 94.7) < 0.1, loc
    # (polozenie i skala wzgledne, rodzic przeskalowany ~0.38: swiat = z ok. +23 cm, bryla ok. 0.45)
    set_tail_prop(a, i, 20 + 1 + 72, 24, vec3(0.0, 0.0, 60.0))
    set_tail_prop(a, i, 20 + 1 + 24, 24, vec3(1.2, 1.2, 1.2))
    # Siedzenie zamiast spania (Z1): BedComponent `Bed` (eksport 1) gra montaz lozka; podmiana na montaz siedziska
    # (AM_PlayerM_Interact_ChairIdle, sekcja "Default", jak RestingArea w BP_BaseBuilding_Seat), profil kamery namiotu -> brak,
    # PlayerRestingTransformSettings: wysokosc 105 -> 88 (siedzisko), przod 15 -> 0.
    rename_paths(a, [("AM_PlayerM_Bed_Sleep", "AM_PlayerM_Interact_ChairIdle")])
    i = 0; b = export_bytes(a, i); assert a.exports[i]["name"] == "Bed_GEN_VARIABLE" and len(b) == 77 and b[:5] == bytes.fromhex("8202020d01")
    assert a.ref(struct.unpack_from("<i", b, 5)[0]) == "import:AM_PlayerM_Interact_ChairIdle" and a.names[struct.unpack_from("<I", b, 9)[0]] == "SleepLoop"
    assert a.ref(struct.unpack_from("<i", b, 17)[0]) == "import:SummonShelterRestingModeCameraProfile" and b[25:28] == bytes.fromhex("800704")
    assert struct.unpack_from("<ff", b, 28) == (105.0, 15.0)
    (sec,) = a.insert_export_names(["Default"])
    a.replace_export_bytes(i, 9, 8, struct.pack("<II", sec, 0))
    a.replace_export_bytes(i, 17, 4, struct.pack("<i", 0))
    a.replace_export_bytes(i, 28, 8, struct.pack("<ff", 88.0, 0.0))
    out = os.path.join(BUILD, rel(ACTOR_PKG)); a.save(out)
    b = Asset(out); assert b.pkgname == ACTOR_PKG and b.exports[1]["name"] == "BP_Magic_Toaleta_C"
    assert b.names[struct.unpack_from("<I", export_bytes(b, 0), 9)[0]] == "Default" and not any("Bed_Sleep" in n for n in b.names)
    assert not any("SummonShelter" in n and "BP_Magic" in n for n in b.names) and BARREL_NAME in b.names
    assert b.exports[64]["size"] == 297 and b.exports[63]["size"] == 166 + 24 and b.exports[62]["size"] == 277
    assert b.exports[-1]["offset"] - b.total_header + b.exports[-1]["size"] == len(b.e) - 4
    print("spell actor:", ACTOR_PKG.rsplit("/", 1)[1], "names", b.names_count, "beczka, skala", S)

def build_spell_visualizer():
    """Duch celowania czaru (widoczny przy rzucaniu): klon wizualizatora namiotu z siatka beczki i skala."""
    a = Asset(os.path.join(LEGACY, rel(VIS_SRC)))
    rename_paths(a, [(VIS_SRC, VIS_PKG), ("BP_SpellPlacementVisualizer_SummonShelter", "BP_SpellPlacementVisualizer_Toaleta"),
                     (TENT_MESH_PKG, BARREL_PKG), (TENT_MESH_NAME, BARREL_NAME)])
    i = 14; b, frags = smc_check(a, i, "StructureBody", 8)
    assert frags == [(4, 1, False), (38, 1, False), (114, 1, False), (4, 1, False)] and len(b) == 68   # [4],[43],[158],[163] RelativeRotation
    a.replace_export_bytes(i, 6, 2, struct.pack("<H", 0x0504))   # ostatni fragment: skip 4, 2 wartosci ([163],[164]), last
    S = BARREL_SCALE; set_tail_prop(a, i, 20, 0, vec3(S, S, S))
    out = os.path.join(BUILD, rel(VIS_PKG)); a.save(out)
    c = Asset(out); assert c.pkgname == VIS_PKG and c.exports[0]["name"] == "BP_SpellPlacementVisualizer_Toaleta_C" and c.exports[14]["size"] == 92
    assert BARREL_NAME in c.names and not any("Tent_01" in n or "Visualizer_SummonShelter" in n for n in c.names)
    assert c.exports[-1]["offset"] - c.total_header + c.exports[-1]["size"] == len(c.e) - 4
    print("spell visualizer:", VIS_PKG.rsplit("/", 1)[1], "StructureBody", c.exports[14]["size"], "B")

def build_spell_data():
    a = Asset(os.path.join(LEGACY, rel(SPELL_SRC)))
    rename_paths(a, [(SPELL_SRC, SPELL_PKG), ("USD_SummonShelter", "USD_Toaleta"),
                     (ACTOR_SRC, ACTOR_PKG), ("BP_Magic_SummonShelter_C", "BP_Magic_Toaleta_C"),
                     (VIS_SRC, VIS_PKG), ("BP_SpellPlacementVisualizer_SummonShelter_C", "BP_SpellPlacementVisualizer_Toaleta_C")])
    replace_fstring(a, "spell_summonshelter", SPELL_INTERNAL)
    replace_fstring(a, "tcLjt0ov83RbyYKJZMDaMQ", SPELL_PERSISTENCE_ID)
    replace_fstring(a, "Summon Shelter", SPELL_DISPLAY)
    replace_fstring(a, "B4590EBD4BBCD32D423DB4945C7F8A6F", SPELL_KEY)
    # koszt run (eksport 2 = SpellModule_CostItems): [import ITEM_Rune_Astral][10], [import ITEM_Rune_Earth][10]
    s0, t0 = a.export_span(1); e = bytes(a.e[s0:t0]); ten = struct.pack("<i", 10)
    for item in ("ITEM_Rune_Astral", "ITEM_Rune_Earth"):
        idx = -([im["name"] for im in a.imports].index(item) + 1)
        pat = struct.pack("<i", idx) + ten; assert e.count(pat) == 1, item
        a.replace_export_bytes(1, e.index(pat) + 4, 4, struct.pack("<i", SPELL_RUNE_COST)); e = bytes(a.e[s0:t0])
    out = os.path.join(BUILD, rel(SPELL_PKG)); a.save(out)
    b = Asset(out); assert b.pkgname == SPELL_PKG and b.exports[4]["name"] == "USD_Toaleta"
    assert [x["size"] for x in b.exports[:4]] == [30, 57, 26, 37] and b.exports[4]["offset"] - b.total_header + b.exports[4]["size"] == len(b.e) - 4
    print("spell data:", SPELL_PKG.rsplit("/", 1)[1], "uexp", len(b.e))

def patch_actor_metadata(pairs):
    """ActorMetaData (base64) zawiera FStringi ze sciezka pakietu i nazwa klasy - podmiana z poprawka dlugosci."""
    import base64
    def f(val):
        b = base64.b64decode(val)
        for old, new in pairs:
            ob = fstring_bytes(old); nb = fstring_bytes(new); assert b.count(ob) == 1, old; b = b.replace(ob, nb)
        return base64.b64encode(b).decode("ascii")
    return f

def registry_clone_blueprint(reg, src_pkg, new_pkg, src_bp, new_bp):
    """Klon wpisow Blueprint + BlueprintGeneratedClass (tagi ze sciezka/klasa podmienione)."""
    sub = lambda v: v.replace(src_pkg, new_pkg).replace(src_bp, new_bp)
    gen = lambda v: (v[0], new_bp + "_C", new_pkg)
    common = {"ActorMetaData": patch_actor_metadata(((src_pkg, new_pkg), (src_bp + "_C", new_bp + "_C"))),
              "ImplementedInterfaces": sub, "BlueprintPath": sub, "ModuleName": sub, "GeneratedClass": gen}
    reg.clone_asset(src_pkg, new_pkg, common, src_bp, new_bp)
    reg.clone_asset(src_pkg, new_pkg, common, src_bp + "_C", new_bp + "_C")

def registry_add_spell(reg):
    reg.clone_asset(SPELL_SRC, SPELL_PKG, {"InternalName": SPELL_INTERNAL, "PersistenceID": SPELL_PERSISTENCE_ID})
    registry_clone_blueprint(reg, ACTOR_SRC, ACTOR_PKG, "BP_Magic_SummonShelter", "BP_Magic_Toaleta")
    registry_clone_blueprint(reg, VIS_SRC, VIS_PKG, "BP_SpellPlacementVisualizer_SummonShelter", "BP_SpellPlacementVisualizer_Toaleta")

def registry_add_building_actor(reg):
    registry_clone_blueprint(reg, BACTOR_SRC, BACTOR_PKG, "BP_BaseBuilding_Chair_Stool", "BP_BaseBuilding_Toaleta")
    reg.clone_asset(DD_SRC, DD_PKG, {})

def build_registry(src, out_dir):
    """Scala wpis toalety z danym AssetRegistry.bin (klient i serwer maja osobne rejestry)."""
    reg = Registry().parse(open(src, "rb").read())
    a = reg.clone_asset(SRC_PKG, NEW_PKG, {"InternalName": INTERNAL, "PersistenceID": PERSISTENCE_ID})
    registry_add_spell(reg); registry_add_building_actor(reg)
    os.makedirs(out_dir, exist_ok=True)
    out = os.path.join(out_dir, "AssetRegistry.bin"); open(out, "wb").write(reg.serialize())
    chk = Registry().parse(open(out, "rb").read()); x = chk.find(NEW_PKG)
    assert x and x["object_path"] == NEW_PKG.rsplit("/", 1)[0] and chk.find(SPELL_PKG) and chk.find(ACTOR_PKG, "BP_Magic_Toaleta_C")
    assert chk.find(BACTOR_PKG, "BP_BaseBuilding_Toaleta_C") and chk.find(BACTOR_PKG, "BP_BaseBuilding_Toaleta") and chk.find(DD_PKG)
    assert chk.find(VIS_PKG, "BP_SpellPlacementVisualizer_Toaleta_C") and chk.find(VIS_PKG, "BP_SpellPlacementVisualizer_Toaleta")
    print("registry:", out, "assets", len(chk.assets))
    for pkg, nm in ((ACTOR_PKG, "BP_Magic_Toaleta"), (ACTOR_PKG, "BP_Magic_Toaleta_C"), (SPELL_PKG, None), (BACTOR_PKG, "BP_BaseBuilding_Toaleta_C")):
        for k, _, v in chk.asset_tags(chk.find(pkg, nm)):
            if k in ("GeneratedClass", "BlueprintPath", "ModuleName", "InternalName", "PersistenceID"): print("   ", nm or "USD", k, v)

def pack(out_dir, registry_dir):
    """retoc to-zen (assety -> utoc/ucas) + pakwrite (AssetRegistry.bin -> .pak o tej samej nazwie)."""
    import subprocess
    if os.path.isdir(out_dir): shutil.rmtree(out_dir)
    os.makedirs(out_dir)
    utoc = os.path.join(out_dir, "zzz_NeedsMod_P.utoc")
    subprocess.run([os.path.join(ROOT, "tools", "retoc", "retoc.exe"), "to-zen", "--version", "UE5_6", os.path.dirname(BUILD), utoc], check=True)
    subprocess.run([sys.executable, "-I", os.path.join(ROOT, "tools", "pakwrite.py"), os.path.join(out_dir, "zzz_NeedsMod_P.pak"), os.path.dirname(registry_dir)], check=True)
    for f in sorted(os.listdir(out_dir)): print("  pak:", f, os.path.getsize(os.path.join(out_dir, f)), "B")

if __name__ == "__main__":
    for d in (os.path.dirname(BUILD), os.path.dirname(BUILD_PAK), os.path.dirname(BUILD_PAK_SERVER), os.path.dirname(BUILD_PAK_SERVER_WIN)):
        if os.path.isdir(d): shutil.rmtree(d)
    build_piece(); build_catalogue(); build_perk(); build_building_actor(); build_derived_data(); build_spell_actor(); build_spell_visualizer(); build_spell_data()
    build_registry(os.path.join(ROOT, "work", "pak", "RSDragonwilds", "AssetRegistry.bin"), BUILD_PAK)
    build_registry(os.path.join(ROOT, "work", "server_pak", "RSDragonwilds", "AssetRegistry.bin"), BUILD_PAK_SERVER)
    has_win = os.path.isfile(SERVER_WIN_REGISTRY)
    if has_win: build_registry(SERVER_WIN_REGISTRY, BUILD_PAK_SERVER_WIN)
    else: print("(brak rejestru serwera Windows:", SERVER_WIN_REGISTRY, "- wariant out_server_win pominiety)")
    if "--pack" in sys.argv:
        pack(os.path.join(ROOT, "work", "out"), BUILD_PAK); pack(os.path.join(ROOT, "work", "out_server"), BUILD_PAK_SERVER)
        if has_win: pack(os.path.join(ROOT, "work", "out_server_win"), BUILD_PAK_SERVER_WIN)
