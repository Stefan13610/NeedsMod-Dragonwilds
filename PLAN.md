# NeedsMod (pecherz) dla RuneScape: Dragonwilds - plan implementacji

Dla agenta implementujacego. Przeczytaj najpierw `ANALIZA.md` (fakty, ryzyka, zrodla) oraz
`Palword\MOD\NeedsMod\README.md` (poza tym repozytorium) i `NOTES.md` (pierwowzor z Palworld; zwlaszcza
sekcja "Threading" - te same zasady obowiazuja tutaj).

Gra: `D:\SteamLibrary\steamapps\common\RSDragonwilds` (Steam buildid 27268064, UE 5.6.1).
Folder roboczy moda: ten katalog (katalog repozytorium).
Nazwa moda: `NeedsMod` (folder `ue4ss\Mods\NeedsMod\Scripts\main.lua` + `enabled.txt`).

## Cele (z rozmowy z uzytkownikiem)

1. Pecherz jako 4. wskaznik obok jedzenia / picia / odpoczynku. Rosnie z czasem i po piciu/jedzeniu.
   Progi: spowolnienie, komunikaty, wymuszona ulga z kara.
2. Ulga tylko w toalecie (analogicznie do odpoczynku w lozku). Toaleta = tani budynek w menu budowania.
3. Czar "Summon Privy" wyczarowujacy toalete (wzor: wbudowany czar Summon Shelter, ktory stawia namiot z lozkiem).
4. Wlaczanie/wylaczanie mechaniki skrotem klawiszowym i w menu.
5. Instalacja dla znajomych nietechnicznych ma byc jak najmniej uciazliwa. Paczka reczna = ostatecznosc.
   Serwer: uzytkownik ma dostep FTP do serwera dedykowanego (hosting nieznany - zapytac).
6. Widocznosc stanu innych graczy: nieobowiazkowa (nice to have).

## Faza 0 - srodowisko i weryfikacja nazw (1 dzien) - OBOWIAZKOWA PRZED KODEM

0.1 Zainstaluj UE4SS. Sprobuj najpierw **UE4SS 4.0.0 dla Dragonwilds** (RuneSchema 1.0.2 go wymaga),
    w razie crasha na menu glownym **3.0.1-gf6d5f942** ("UE4SS Steam (latest)", Nexus mod 4).
    Rozpakuj do `RSDragonwilds\Binaries\Win64\` (dwmapi.dll obok RSDragonwilds-Win64-Shipping.exe,
    folder `ue4ss` obok). Sprawdz `ue4ss\UE4SS.log` (brak "Fatal Error"). Zanotuj dzialajaca wersje w
    `NOTES.md` tego projektu. Pobieranie z Nexusa wymaga przegladarki/logowania - popros uzytkownika,
    jesli automat dostanie 403.
0.2 Wlacz w `UE4SS-settings.ini`: `ConsoleEnabler`, `[ObjectDumper]`, `GuiConsoleEnabled=1`, i zrob
    **dump obiektow** (Ctrl+O w GUI UE4SS lub `[Debug] ... DumpObjects`) oraz dump CXX headers
    (`[General] bUseUObjectArrayCache`, "Dump CXX Headers"). Zapisz dumpy w `dumps/` (nie commitowac, duze).
0.3 W dumpie potwierdz i wpisz do `NOTES.md`:
    - klasy komponentow potrzeb: `SustenanceComponent`, `HydrationComponent`, komponent odpoczynku (Endurance),
      ich propertiesy (`Current*`, `CurrentMax*`) i funkcje zmieniajace (np. `AddHydration`, `SetEndurance`,
      `ModifyEndurance`) - potrzebne do kary za auto-ulge (obnizenie odpoczynku) i do hookow.
    - komponent ruchu gracza i property predkosci; czy gra nadpisuje `MaxWalkSpeed` co tick.
    - widgety HUD: `WBP_SurvivalCore_Upkeep_Hydration/_Sustenance/_Endurance`, ich rodzic (kontener, w ktorym
      lezy trojka pierscieni - tam wstawimy czwarty), `SegmentedRadialBar`, `RadialImage`, `Icon`.
    - interakcja z meblami: klasa aktora stolka/krzesla/lozka (`BUILDING_Stool`? `BP_Stool_C`?),
      komponent interakcji gracza i stan "siedzi/odpoczywa" (nazwa funkcji/property; odpowiednik
      `GetCurrentAction` z Palworld). Hook kandydat: funkcja rozpoczynajaca odpoczynek (np. `StartRest`,
      `BeginSit`, `Server_Interact`).
    - czar: sciezka `USD_SummonShelter` (prawdopodobnie `/Game/Gameplay/UtilityMagic/PerkSpells/SummonShelter/USD_SummonShelter`),
      jego moduly (`SpellModule_*`), w ktorym module jest referencja do aktora namiotu i jak jest stawiany
      (funkcja spawn/budowanie). Sciezka danych budynku namiotu (`BUILDING_SummonedShelter`?).
    - system buffow/statusow gry (jesli jest): klasa, lista ID, funkcje Add/Remove, replikacja - kanal na
      efekt widoczny dla innych i na kare.
    - jak gra identyfikuje aktora budynku po stronie Lua (`BuildingPieceData` -> `DisplayName`, `PieceTag`).
0.4 Zainstaluj RuneSchema 1.0.2 (`ue4ss\Mods\RuneSchema`, `RuneSchema : 1` w mods.txt), sprawdz log
    `[RuneSchema] v1.0.2 loaded`. Sprawdz, czy SpellFramework uruchamia sie na wybranej wersji UE4SS
    (jesli nie - fork z poprawkami albo port potrzebnych fragmentow; licencja: sprawdz LICENSE repo).
0.5 Zapytaj uzytkownika o hosting serwera (nazwa, panel, czy mozna zmienic komende startowa / zmienne
    srodowiskowe / wybrac build Windows). Od odpowiedzi zalezy Faza 5.

## Faza 1 - rdzen: licznik + HUD + skrot + menu (2-3 dni)

Struktura `NeedsMod/Scripts/` (port architektury z Palworld, kod silnikowy od nowa):
- `config.lua` - wszystkie stale: tempo wzrostu/min, skok po piciu (np. +25% wartosci wypitej), po jedzeniu
  (+10%), progi (70 spowolnienie lekkie, 85 ciezkie, 95 ostrzezenie, 100 auto-ulga), kara (odpoczynek -15,
  "Wetness" debuff jesli gra ma analog), klawisze (domyslnie: F6 wlacz/wylacz mod, F7 pokaz wartosc,
  F8 reczna ulga tylko debug), `ENABLED_DEFAULT = true`.
- `util.lua` - log z prefiksem `[NeedsMod]`, `safe()` (pcall + log), scheduler na watku gry
  (`LoopInGameThreadWithDelay` jesli dostepne, inaczej `LoopAsync` + `ExecuteInGameThread`), helpery
  gracza (`GetPlayerController`, warunek `pc.InventoryComponent` valid jak w AutoEat), zapis/odczyt
  `saved_<CharacterGuid>.txt` (stan licznika + ustawienia per postac; licznik ma przezyc relog).
- `meter.lua` - wartosc 0-100, tick co 1 s na watku gry; wzrost w czasie; obserwacja
  `HydrationComponent.CurrentHydration` i `SustenanceComponent.CurrentSustenance` (delta dodatnia miedzy
  tickami = wypito/zjedzono -> skok licznika; alternatywnie hook `UseItemFromInventory` i klasa ItemData).
  Pauza gdy `HealthComponent:IsDead()`, w menu glownym, gdy mod wylaczony.
- `hud.lua` - czwarty pierscien: skopiuj strukture widgetu `WBP_SurvivalCore_Upkeep_Hydration` (Overlay +
  Image tla + Image wypelnienia + Icon + tekst), zbuduj z `/Script/UMG.*` przez `StaticConstructObject`,
  dodaj do tego samego kontenera co trzy pierscienie (`AddChildToHorizontalBox` / `AddChildToOverlay` wg
  dumpu). Tekstury: wlasne PNG w `NeedsMod/Art/` ladowane `KismetRenderingLibrary:ImportFileAsTexture2D`
  (ring_back.png, ring_fill.png, icon_bladder.png). Kolor: zolty -> pomaranczowy -> czerwony. Odswiezanie
  co 0.5 s. Odbuduj po `PlayerController:ClientRestart` (hook) - stare widgety po respawnie crashuja.
  Fallback jesli kontener nie przyjmie dziecka: wlasny CanvasPanel na `WidgetTree.RootWidget` z pozycja
  z configu.
- `effects.lua` - spowolnienie (nazwany modyfikator predkosci; jesli gra nadpisuje co tick -> re-apply co
  100 ms jak legacy w Palworld), komunikaty (znajdz w dumpie toast/notyfikacje gry, np. widget uzywany przez
  SpellFramework `Toast`), montaz/animacja "ulgi" (kandydat: emote siedzenia/kucania z dumpu; opcjonalne),
  dzwiek (opcjonalne, Wwise/MetaSounds - sprawdz w dumpie).
- `relief.lua` - ulga reczna (debug), auto-ulga przy 100 (blokada ruchu 4 s + kara), ulga w toalecie
  (Faza 3) - licznik do 0, pelen "flow" jak w Palworld (`isManual`, `indefinite`).
- `menu.lua` - (a) `modmenu.txt` wpis do Mod Menu (jesli uzytkownik ma Mod Menu) z przelacznikami:
  Wlaczony, Pokaz pierscien, Spowolnienie, Auto-ulga, Tempo; (b) wlasny prosty panel UMG otwierany
  klawiszem (wzor: SpellFramework `sf/ui.lua` - UserWidget + CanvasPanel + Border + TextBlock + CheckBox).
- `main.lua` - laduje moduly, rejestruje keybindy (`RegisterKeyBind` z `U.OnGameThread`), startuje
  scheduler, `enabled.txt`.

Definition of done Fazy 1: pierscien widoczny i rosnie; picie podbija; przy 85 widoczne spowolnienie; przy
100 auto-ulga z kara i komunikatem; F6 wylacza wszystko (pierscien znika, predkosc wraca); stan przezywa
relog; brak crashy przez 30 min gry w tym respawn i wejscie do vaultu. Log bez bledow Lua.

## Faza 2 - toaleta jako budynek (1-2 dni, bez modelu)

2.1 RuneSchema: `RuneSchema/mods/NeedsMod/buildings/10-privy.jsonc`:
    `"Privy": { "$Clone": "<sciezka BUILDING_Stool z dumpu>", "Properties": { "DisplayName": "Wygodka",
    "Description": "...", "Category": "<kategoria mebli>", "DisplayIcon": "<istniejaca ikona>",
    "ConstructionXPOnBuild": 10 }, "Requirements": [ {"ItemData": "<ITEM_AshPlank>", "Amount": 2},
    {"ItemData": "<ITEM_Stone lub Log>", "Amount": 1} ], "Overrides": { "Placement": {"bCanOnlyBePlacedOnGround": true} },
    "Unlock": true, "AddTo": {"Collection": "<kolekcja mebli>", "PageIndex": 0} }` + `NeedsMod : 1`
    w `runeschema.txt`. Zwaliduj wobec `schemas/buildings.schema.json`. Sprawdz, czy wpis pojawia sie w
    menu B, da sie postawic, zapisuje sie po relogu, da sie na nim usiasc (dziedziczy po stolku).
2.2 Lua: rozpoznanie "gracz siedzi na toalecie": hook na funkcje interakcji/odpoczynku z 0.3, target =
    aktor, ktorego `BuildingPieceData.DisplayName == "Wygodka"` (lub `PieceTag` ustawiony w JSON).
    Po 1.5 s siedzenia: `relief` (bez montazu, nie przerywac animacji siedzenia gry), licznik -> 0,
    bonus: odpoczynek +5. Jesli hook na siedzenie sie nie uda: fallback = dystans < 150 cm od aktora
    toalety + przytrzymanie klawisza (config `RELIEF_KEY`).
2.3 Tryb awaryjny bez RuneSchema (serwer vanilla): komenda w menu "Oznacz jako toalete" - celowany
    vanilla stolek dostaje ID zapisany w `saved_<guid>.txt`; ulga dziala na oznaczonych. Dzieki temu mod
    dziala na kazdym serwerze, nawet bez budynku.

## Faza 3 - czar Summon Privy (1-2 dni)

3.1 Najpierw sprobuj drogi "czysty klon danych": klon `USD_SummonShelter` + klon `OwningPerk`
    (jak CreateSpell w SpellFramework), w module spawnu podmien referencje namiotu na dane/aktor toalety
    z Fazy 2; rejestracja w `UtilitySpellDataSubsystem`; wpis w Spellbooku w kategorii Construction.
    Koszt: 5 Earth + 5 Astral (tanszy niz Shelter), cooldown 30 s.
3.2 Jesli moduly nie daja sie podmienic z Lua: SpellFramework z `base = "SummonShelter"` i `OnCast`, ktory
    wola funkcje stawiania budynku z 0.3 (w miejscu `sf.Location(ctx)` + trace do ziemi).
3.3 Odblokowanie: czar widoczny dopiero gdy `ProgressComponent` ma Construction >= 10 **lub** gracz
    postawil toalete chocby raz (flaga w saved). Zablokowany: nie rejestruj w Spellbooku.
3.4 Ograniczenie do zapisania w README: dziala u hosta swiata i w singlu; na serwerze dedykowanym tylko
    jesli serwer ma UE4SS + te same skrypty (Faza 5).

## Faza 4 - model toalety (opcjonalna, 1-3 dni, najciezsza)

4.1 Przejrzyj dump `SM_*`/`BP_*` pod katem istniejacego propu (wiadro, kubel, deska, kabina, latryna w
    wioskach NPC). Jesli jest - `BuildableActor` z klonu wskazuje na jego aktora i Faza 4 konczy sie tu.
4.2 Inaczej model: (a) CC0 - Quaternius "LowPoly Medieval Village Pack", Kenney "Retro Medieval Kit",
    Poly Pizza (filtr CC0) - szukac "outhouse"; (b) Blender (`winget install BlenderFoundation.Blender`),
    prosta kabina low-poly 300-800 tris, 1 material, tekstura 512 px, skala: wysokosc 220 cm, origin na ziemi,
    eksport FBX (Z up, 1 unit = 1 cm).
4.3 Pipeline do gry: pobierz "RSDW Custom Builds - Modder Kit" (Nexus 436, wymaga UE 5.6 z Epic Games
    Launcher, retoc, Python 3, .NET 8) - zawiera projekt UE z bazowymi klasami i manager "build & install".
    Import FBX, material instance, Blueprint `BP_Privy` jako dziecko bazowego aktora budowlanego, content
    pod `/NeedsMod/`, cook, retoc -> `.pak/.utoc/.ucas` do `RuneSchema/mods/NeedsMod/paks/NeedsMod/`.
    Ikona: PNG 256 px -> tekstura w tym samym paku, `DisplayIcon` na nia.
    Pak laduje sie tylko po pelnym restarcie gry. Nie wkladaj paka do `Content/Paks` gry.

## Faza 5 - dystrybucja i serwer (1-2 dni)

5.1 Instalator jednoklikowy (rekomendacja): skrypt PowerShell skompilowany do exe (ps2exe) lub maly
    program .NET: znajduje gre (rejestr Steam / libraryfolders.vdf), pobiera z GitHub Releases
    `ue4ss.zip` (wersja z 0.1), `NeedsMod.zip`, `RuneSchema.zip`, weryfikuje SHA-256, rozpakowuje,
    dopisuje `NeedsMod : 1` / `RuneSchema : 1` do mods.txt bez ruszania innych modow, tworzy skrot
    "Aktualizuj NeedsMod". Komunikaty po polsku. Nic wiecej nie wymaga od znajomego.
5.2 Autoaktualizacja: mod przy starcie czyta lokalne `version.txt`; instalator/skrot "Aktualizuj" pobiera
    `latest.json` z GitHub. Opcjonalnie: zadanie harmonogramu Windows przy logowaniu, ktore ciche
    aktualizuje (za zgoda przy instalacji).
5.3 Publikacja na CurseForge jako drugi kanal (instalacja jednym kliknieciem w aplikacji CurseForge).
5.4 Serwer (zalezne od odpowiedzi z 0.5):
    - Panel pozwala na LD_PRELOAD / zmiane komendy: linuksowy fork UE4SS (`ocristopfer/RE-UE4SS` linux-v3):
      `Binaries/Linux/ue4ss/libUE4SS.so`, `VTableLayout.ini` + `UE4SS_Signatures/` z `.sym` serwera,
      `LD_PRELOAD` w komendzie startowej, mody w `Binaries/Linux/ue4ss/Mods/`. Wtedy serwerowa czesc
      NeedsMod: (a) RuneSchema serwerowo (jesli dziala na Linux - niezweryfikowane), (b) "straznik":
      wykrywanie klientow z modem i kick z komunikatem + link (kanal klient->serwer do znalezienia:
      hook na funkcje RPC wolana przez klienta z argumentem tekstowym, np. chat/emote/rename), (c) ewentualna
      synchronizacja stanow przez istniejacy replikowany mechanizm (buff/emote).
    - Panel pozwala wybrac build Windows (Wine): to samo z UE4SS Windows 4.0.0/3.0.1 i RuneSchema (dziala).
    - Tylko FTP: wgrac jedynie paki do `Content/Paks/~mods` (mesh toalety, jesli Faza 4). Logika zostaje
      kliencka, toaleta z RuneSchema moze byc blokowana (RS-NET-003) -> tryb awaryjny 2.3.

## Zasady kodu (z doswiadczen Palworld)

- Wszystko, co dotyka UObject, na watku gry. Zadnych surowych `LoopAsync` z dostepem do silnika.
- Kazde wywolanie silnika w `pcall` z logiem kroku, zeby crash dal sie zlokalizowac po logu.
- Nie dotykaj obiektow z poprzedniego swiata po `ClientRestart`/zmianie mapy - resetuj cache.
- Config w jednym pliku, nazwy klas/sciezek w `config.lua` w jednym miejscu (lamia sie przy patchach).
- `NOTES.md` w tym folderze: co sprawdzone, co nie dziala, z data i buildem gry.
- Licencje: Rune-UI - nie kopiowac kodu; SpellFramework/AutoEat - sprawdzic LICENSE przed uzyciem fragmentow;
  RuneSchema MIT.

## Pytania otwarte do uzytkownika

1. Hosting serwera i mozliwosc zmiany komendy startowej / wyboru buildu Windows (decyduje o Fazie 5.4).
2. Czy chcesz wlasny model (Faza 4) juz w pierwszej wersji, czy najpierw MVP na meshu stolka?
3. Czy gracze maja juz UE4SS / Mod Menu / inne mody (konflikty HUD, wersja UE4SS)?
4. Nazwa po polsku: "Wygodka", "Latryna", "Ustep"? Nazwa czaru: "Przywolaj Wygodke"?
