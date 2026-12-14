# NeedsMod - plan moda serwerowego (pak z assetami) dla serwera dedykowanego 4netplayers

Data: 2026-12-13. Uzupelnia `PLAN.md` (Fazy 4-5). Fakty wyjsciowe w `NOTES.md` (sekcje "Serwer dedykowany" i
"Sesja 19:18-19:29"). Dla agenta: czytaj to po kolei, odhaczaj `[x]` i dopisuj daty + build do `NOTES.md`.

## Dlaczego pak, a nie Lua

Serwer jest linuksowy i vanilla: UE4SS i RuneSchema istnieja tylko na Windows, wiec skrypt moda nigdy nie
uruchomi sie po stronie serwera. Jedyne, co serwer Dragonwilds moze przyjac, to **assety** w paku
(`RSDragonwilds/Content/Paks/~mods/<nazwa>.{pak|utoc|ucas}`): nowy budynek (BuildingPieceData + aktor) i nowy czar
(UtilitySpellData). Serwer wtedy "zna" toalete i czar, replikuje je klientom, a klient z NeedsMod tylko czyta stan.
Ten sam pak musi byc u serwera **i u kazdego klienta** (assety musza byc identyczne po obu stronach).

## Co jest u uzytkownika (sprawdzone 2026-12-13)

- Blender 5.3.1 (`C:\Program Files\Blender Foundation\Blender 5.3`, dziala headless).
- **Brak Unreal Engine** (zaden `UE_5.x`), brak Epic Games Launcher. Bez edytora nie da sie upiec nowego modelu
  (StaticMesh) ani nowego Blueprintu. Da sie natomiast **klonowac i edytowac gotowe upieczone assety danych**
  (BuildingPieceData, UtilitySpellData) narzedziami spoza UE, bo mamy `dumps/RSDragonwilds-5.6.1-269512...usmap`.
- .NET 8/10 runtime (dla UAssetGUI), brak SDK (nie zbudujemy wlasnego programu C#). Python 3.14. Brak narzedzi do pakow.
- Klient: `Content/Paks/RSDragonwilds-Windows.{pak,utoc,ucas}` + `global.*` (IoStore), folder `LogicMods` (UE4SS).
  Serwer: `RSDragonwilds-LinuxServer.{pak,utoc,ucas}` + `global.*`. Brak `~mods` po obu stronach.
- FTP serwera ma prawa zapisu, ale obowiazuje zasada uzytkownika: **tylko odczyt** do czasu wyraznej zgody.

## Decyzje potrzebne od uzytkownika (bez nich fazy sa zablokowane)

1. **Zgoda na zapis na FTP** (`Content/Paks/~mods/`) i na restart serwera z panelu 4netplayers - Faza S3.
2. **Model toalety**: (a) bez edytora UE - toaleta uzywa istniejacej siatki gry (stolek / beczka / inny prop)
   z nowa nazwa i opisem; (b) wlasny model z Blendera - wymaga instalacji Unreal Engine 5.6 (Epic Games Launcher,
   ~60 GB) do upieczenia StaticMesh. Domyslnie robimy (a), (b) jako Faza S5 opcjonalna.
3. **Narzedzia**: `retoc` (rozpakowanie IoStore i pakowanie do IoStore) oraz `UAssetGUI` (edycja assetow przez JSON z usmap).
   Pobranie/uruchomienie packera moze zostac zablokowane w trybie auto (tak bylo z `repak`) - wtedy uzytkownik
   uruchamia je sam komenda `! ...` z podanych instrukcji.

## Faza S0 - rozpoznanie i narzedzia (gotowe = mamy oryginalne assety w JSON)

- [x] S0.1 Pobrac `retoc` (github trumank/retoc, release win64) do `tools/retoc/` i `UAssetGUI` (github atenfyr/UAssetGUI)
      do `tools/UAssetGUI/`. Zanotowac wersje w NOTES.md. Jesli blokada: instrukcja dla uzytkownika.
- [x] S0.2 `retoc list` na `RSDragonwilds-Windows.utoc` - czy IoStore jest szyfrowany (AES) i czy widac sciezki
      `/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Interior_Stool`,
      `/Game/Gameplay/UtilityMagic/PerkSpells/SummonShelter/USD_SummonShelter` i aktora stolka. Jesli szyfrowany:
      klucz AES trzeba zdobyc z pamieci gry (osobna decyzja, nie robimy bez pytania).
- [x] S0.3 `retoc unpack` z filtrem na: stolek (data + aktor BP + mesh/material referencje), USD_SummonShelter
      (+ moduly), `BUILDPIECE_*` z kategorii Comfort (do porownania), `DefaultGame.ini`/`DefaultEngine.ini`
      z paka (AssetManager: skad gra bierze liste BuildingPieceData - katalog skanowany czy lista jawna).
- [x] S0.4 (zastapione wlasnymi narzedziami `tools/legacy_asset.py`, bez UAssetGUI) `UAssetGUI tojson` z usmap na kazdym z pobranych assetow -> `work/json/*.json`. Potwierdzic, ze
      `fromjson` odtwarza bajt w bajt (round-trip) - inaczej narzedzie nie nadaje sie do edycji.
- [x] S0.5 Ustalic mechanizm rejestracji: jak `OnProcessingComplete() : BuildingPieceData data assets loaded: 1186`
      zbiera assety (AssetManager PrimaryAssetTypes w DefaultGame.ini? skan katalogu?). Od tego zalezy, czy nowy
      asset w `~mods` w ogole zostanie zauwazony. Jesli lista jest jawna (np. DataTable/registry asset) - trzeba
      podmienic ten asset (patch), a nie tylko dodac nowy.

## Faza S1 - pak testowy "czy ~mods w ogole dziala" (gotowe = widac zmiane w grze)

- [x] S1.1 Najprostszy patch: klon `BUILDPIECE_Interior_Stool` z zmienionym `DisplayName` (np. "Stolek TEST") pod ta
      sama sciezka (override), spakowany `retoc to-zen` jako `~mods/zzz_NeedsModTest_P.{utoc,ucas,pak}`.
- [x] S1.2 Test na kliencie w swiecie lokalnym (host, nie serwer): czy w menu budowania stolek nazywa sie "Stolek TEST".
      Jesli nie: sprawdzic log (`LogPakFile`, `LogIoStore` - czy pak zostal zamontowany), nazwe z `_P`, kolejnosc montowania.
- [ ] S1.3 Dopiero gdy S1.2 dziala: ten sam pak na serwerze (Faza S3) - serwer nie potrzebuje widziec nazwy, ale
      test potwierdza montowanie (`LogPakFile: Mounted` w logu serwera przez FTP).

## Faza S2 - wlasciwe assety: Toaleta + czar (gotowe = toaleta w menu budowania i czar w ksiedze, u hosta)

- [x] S2.1 `BUILDPIECE_Toaleta` = klon stolka: nowa sciezka `/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/
      Comfort/BUILDPIECE_Toaleta`, `DisplayName` "Toaleta", opis, koszt = drewno (bez desek), kategoria Comfort,
      ta sama siatka/aktor co stolek (decyzja 2a) albo inny prop gry. Zmiana nazw wewnetrznych w JSON (NameMap,
      PackageName, Export ObjectName) - skrypt `tools/clone_asset.py` (python, edytuje JSON z UAssetGUI).
- [x] S2.2 Rejestracja w liscie budynkow wg wyniku S0.5 (nowy asset w skanowanym katalogu albo patch registry).
      Jesli potrzebny `AssetRegistry.bin` - `retoc` generuje/patchuje go przy `to-zen` (sprawdzic w docs retoc).
- [ ] S2.3 `USD_PrzywolajToalete` = klon `USD_SummonShelter`: nazwa, koszt run (5 ziemi + 5 astral), cooldown 30,
      modul `AbilityModule_UtilityMagic` wskazuje aktora/BuildingPieceData toalety zamiast namiotu. Wpis do
      ksiegi czarow: ustalic z assetow, jak Summon Shelter trafia do Spellbooka (perk `USkillPerkData` -> patch perka
      albo `NeedsUnlocking=false`, jesli takie pole istnieje w UUtilitySpellData).
- [ ] S2.4 Test u hosta (swiat lokalny): budynek w menu, stawianie, siadanie (RestingArea), czar w ksiedze, rzucenie.
      NeedsMod rozpoznaje toalete po nazwie (TOILET_NAME_SUBSTRINGS zawiera "toaleta") - bez zmian w Lua.
- [x] S2.5 (2026-12-14, Lua 0.2.0) Usunac z NeedsMod hook na OnPlaceSpellInputActionTriggered na stale (gra sama stawia budynek z czaru);
      wylaczyc loader budynkow/czarow RuneSchema dla NeedsMod (JSON-y przestaja byc potrzebne).

## Faza S3 - serwer (gotowe = toaleta dziala na serwerze dedykowanym u 2 graczy)

- [ ] S3.0 UWAGA (2026-12-14): postac, ktora uzyla toalety/czaru, nie wchodzi na serwer bez paka (CharCantLoad) - przed
  wejsciem na 4netplayers czyscic `tools/clean_character.py`, albo testowac moda osobna postacia. Uzytkownik: na razie NIE wgrywamy na 4netplayers.
- [ ] S3.1 Zgoda uzytkownika na zapis FTP. Upload `~mods/<pak>` przez FTP (curl -T), ten sam plik co u klientow.
- [ ] S3.2 Restart serwera z panelu (uzytkownik). W logu serwera: `Mounted`/`LogIoStore` dla naszego paka, brak crashy,
      `BuildingPieceData data assets loaded: 1187`.
- [ ] S3.3 Test z klientami: oboje maja pak + NeedsMod; postawic toalete, usiasc, ulga; czar.
- [ ] S3.4 Sprawdzic po aktualizacji gry / restarcie z panelu, czy `~mods` przetrwal (ryzyko: panel nadpisuje).

## Faza S4 - instalator dla znajomych (Faza 5 z PLAN.md, rozszerzona o pak)

- [ ] S4.1 Jedna paczka: UE4SS + RuneSchema (tylko HUD/Lua) + NeedsMod + pak. Skrypt `install.ps1` (wykrywa Steam, kopiuje,
      ustawia mods.txt), plus `.bat` do dwukliku. Wersjonowanie: `version.txt` + sprawdzenie przy starcie moda.
- [ ] S4.2 Auto-aktualizacja: mod sprawdza `version.txt` na GitHub (release) i wyswietla komunikat w HUD.

## Faza S5 - wlasny model (opcjonalna, wymaga UE 5.6)

- [ ] S5.1 Blender: model toalety (deska z dziura na skrzyni, low-poly, 1 material, ~2k tri), eksport FBX.
- [ ] S5.2 UE 5.6: projekt-kontener, import FBX, upieczenie `SM_Toaleta` + `MI_Toaleta` (cook for Windows + Linux!),
      spakowanie razem z assetami z S2 (BuildingPieceData wskazuje nowa siatke).
- [ ] S5.3 Serwer Linux potrzebuje tych samych pakietow upieczonych dla LinuxServer (osobny cook) - inaczej serwer
      nie zaladuje aktora. To jest glowny koszt tej fazy.

## Zmiany zglosone 2026-12-14 (po tescie beczki; "niekoniecznie teraz")

- [x] Z1 (pak v6 zbudowany 14:25, nietestowany) Beczka z czaru: postac ma SIEDZIEC, nie klasc sie. BedComponent klonu namiotu gra montaz `AM_PlayerM_Bed_Sleep`;
      siedzisko (BP_BaseBuilding_Seat) gra `AM_PlayerM_Interact_ChairIdle` z RestAnimHeightOffset 88. Podmiana montazu,
      sekcji petli, profilu kamery i wysokosci w eksporcie `Bed_GEN_VARIABLE` (build_server_mod.py). Spanie (przeskok nocy)
      moze zostac - do sprawdzenia, czy przeszkadza.
- [x] Z2 (14:55, nietestowane) Ulga TYLKO na toalecie: wylaczyc skrot recznej ulgi (CTRL+F8) poza trybem debug; F10 (toaleta obok) zostaje.
      Auto-ulga przy 100 (kara) zostaje jako "wypadek".
- [x] Z3 (14:55, nietestowane) Ulga trwa: licznik spada 10/s (pelne oproznienie ~10 s) zamiast skoku do 0 po 1,5 s; wstanie z toalety przerywa.
      Komunikat/odpoczynek +5 po zakonczeniu. (relief.lua / toilet.lua, stale w config.lua.)
- [~] Z4 (serwer lokalny stoi 14:37, pak zamontowany, test klienta otwarty) Przed wgraniem na 4netplayers: lokalny serwer dedykowany (SteamCMD app 4019830, Windows) z tym samym pakiem w `~mods`
      + rejestr zbudowany z paka `RSDragonwilds-WindowsServer` (trzeci wariant build_registry). Test: klient laczy sie,
      stawia toalete, czar, ulga. Dopiero potem S3 (Linux, FTP).

## Ryzyka (po kolei od najwiekszego)

1. Gra nie montuje `~mods` na serwerze / kliencie albo nie rejestruje nowych BuildingPieceData (S0.5, S1).
2. IoStore zaszyfrowany - bez klucza AES nie rozpakujemy oryginalow.
3. Panel 4netplayers nadpisuje `Content/Paks` przy aktualizacji - pak znika po kazdym patchu.
4. Replikacja po indeksie (`Server_SpawnBuilding(int32 InBuildingPieceDataIndex)`): klient i serwer MUSZA miec
   identyczna liste - kazdy klient bez paka ma przesuniete indeksy = stawia nie to, co chcial. Pak obowiazkowy u wszystkich.
5. Pakowanie zablokowane w trybie auto - uzytkownik uruchamia packer sam.
