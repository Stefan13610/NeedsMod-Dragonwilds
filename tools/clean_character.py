# Usuwa z lokalnego zapisu postaci (Saved/SaveCharacters/<nazwa>.json) wpisy NeedsMod, zeby postac mogla wejsc na serwer
# BEZ paka (serwer bez paka odrzuca ja: "Failed to load character state" / CharCantLoad).
# Uzycie: python -I tools/clean_character.py <plik.json> [--apply]    (bez --apply tylko raport; gra musi byc ZAMKNIETA)
# Edycja jest tekstowa (reszta pliku bajt w bajt jak zapisala gra); wynik sprawdzany parserem JSON.
import json, sys, shutil, subprocess, datetime
MOD_PREFIX = "NeedsMod"
MOD_CLASSES = {"BP_BaseBuilding_Toaleta_C", "BP_Magic_Toaleta_C"}
FIXED_SLOTS = {"SelectedSpells"}   # listy o stalej liczbie slotow: wpis zamieniamy na "", nie usuwamy

def is_mod(s):
    return isinstance(s, str) and (s.startswith(MOD_PREFIX) or s in MOD_CLASSES)

def clean(obj, path, report):
    """Wersja na strukturze JSON - do raportu i do kontroli wyniku edycji tekstowej."""
    if isinstance(obj, dict):
        for k, v in obj.items(): clean(v, path + "/" + k, report)
    elif isinstance(obj, list):
        hits = [i for i, v in enumerate(obj) if is_mod(v)]
        if hits:
            report.append((path, [obj[i] for i in hits]))
            if path.rsplit("/", 1)[-1] in FIXED_SLOTS:
                for i in hits: obj[i] = ""          # slot zostaje na miejscu, tylko pusty
            else:
                for i in reversed(hits): del obj[i]
        for i, v in enumerate(obj): clean(v, path + "[%d]" % i, report)

def surgical(text):
    nl = "\r\n" if "\r\n" in text else "\n"
    out = []; key = None; drop_close = False
    for line in text.split(nl):
        st = line.strip()
        if drop_close:
            drop_close = False
            if st.startswith("]"):
                if st.endswith(","): out[-1] += ","
                continue
        if st.startswith('"') and st.endswith("["): key = st.split('"')[1]
        val = st.rstrip(",")[1:-1] if (st.startswith('"') and st.rstrip(",").endswith('"') and st.count('"') == 2) else None
        if val is None or not is_mod(val):
            out.append(line); continue
        if key in FIXED_SLOTS:
            out.append(line.replace('"' + val + '"', '""', 1)); continue
        if st.endswith(","):
            continue                                   # nie ostatni element: linia znika
        prev = out[-1]
        if prev.strip().endswith("["):                 # jedyny element: `"klucz": []`
            out[-1] = prev[:-1] + "[]"; drop_close = True; continue
        out[-1] = prev[:-1] if prev.endswith(",") else prev   # ostatni element: przecinek z poprzedniej linii
    return nl.join(out)

def game_running():
    return "RSDragonwilds" in subprocess.run(["tasklist"], capture_output=True, text=True).stdout

def process(path, apply):
    raw = open(path, "rb").read().decode("utf-8"); data = json.loads(raw)
    report = []; clean(data, "", report)
    for p, vals in report: print("usuwam z", p, ":", vals)
    if not report: print("brak wpisow NeedsMod - nic do zrobienia"); return
    text = surgical(raw); cleaned = json.loads(text); check = []; clean(cleaned, "", check)
    assert not check, "po edycji nadal sa wpisy NeedsMod: %r" % check
    assert cleaned == data, "wynik edycji tekstowej rozni sie od wyniku na strukturze JSON"
    print("kontrola: wynik parsuje sie i zgadza ze struktura; %d -> %d B" % (len(raw), len(text)))
    if not apply: print("(proba na sucho; dodaj --apply, zeby zapisac)"); return
    if game_running(): print("BLAD: gra jest uruchomiona - zamknij ja i uruchom ponownie"); sys.exit(2)
    bak = path + "." + datetime.datetime.now().strftime("%Y%m%d_%H%M%S") + ".needsmod.bak"
    shutil.copy2(path, bak); print("kopia:", bak)
    open(path, "wb").write(text.encode("utf-8")); print("zapisano", path)

if __name__ == "__main__":
    process(sys.argv[1], "--apply" in sys.argv)
