# NeedsMod dla RuneScape: Dragonwilds - analiza wykonalnosci

Stan na 2026-12-13. Zrodla: kod istniejacych modow (GitHub), dokumentacja RuneSchema, wiki gry,
strony hostingow serwerow. Nic nie bylo jeszcze sprawdzone w samej grze. Kazdy punkt ma oznaczenie:
**[FAKT]** = potwierdzone w kodzie/dokumentacji, **[PRAWDOP.]** = wynika posrednio,
**[DO SPRAWDZENIA]** = trzeba zweryfikowac w grze po instalacji UE4SS.

Pierwowzor: mod NeedsMod dla Palworld w osobnym folderze `Palword\MOD\NeedsMod` (poza tym repozytorium)
(UE4SS Lua, architektura: config / util-scheduler / meter / relief / effects / movement / net / toilet).

## 1. Srodowisko

| Element | Stan |
|---|---|
| Gra lokalnie | `D:\SteamLibrary\steamapps\common\RSDragonwilds`, Steam buildid 27268064, UE 5.6.1, 54 GB. **[FAKT]** |
| UE4SS zainstalowany | Nie. Folder `RSDragonwilds\Binaries\Win64` jest czysty. **[FAKT]** |
| Anticheat | Brak anticheatu kernelowego; Steam nie deklaruje EAC/BattlEye. Jagex ma "Community Modding Guidelines" (brak platnych modow, brak nadpisywania plikow gry, brak cheatowania w cudzych swiatach). **[PRAWDOP.]** |
| Oficjalny modding | Jagex + CurseForge zapowiedzieli oficjalne wsparcie (przegladarka modow w grze, konsole) na 2027. Dzis nic z tego nie dziala. **[FAKT]** |
| Wersja UE4SS | Dwa obozy: starsze mody (AutoEat, SpellFramework, Rune-UI) budowane na **3.0.1-gf6d5f942** ("UE4SS Steam (latest)" z Nexusa, mod nr 4). RuneSchema 1.0.x i instalator RSence przeszly na **4.0.0**. RuneSchema 1.0.2 pisze wprost: host 3.0.1 nie zaladuje main.dll. **[FAKT]** Ktora wersja dziala z buildem 27268064 i czy SpellFramework dziala na 4.0.0: **[DO SPRAWDZENIA]** - to pierwsze zadanie implementacji. |

## 2. Pecherz jako 4. wskaznik - REALNE

**[FAKT]** Gra trzyma trzy potrzeby jako osobne komponenty na pawnie gracza (z kodu AutoEat):
- `pawn.SustenanceComponent` -> `CurrentSustenance`, `CurrentMaxSustenance` (jedzenie)
- `pawn.HydrationComponent` -> `CurrentHydration`, `CurrentMaxHydration` (picie)
- odpoczynek: na HUD `WBP_SurvivalCore_Upkeep_Endurance`; nazwa komponentu **[DO SPRAWDZENIA]** (prawdopodobnie `EnduranceComponent`)
- `pawn.HealthComponent:IsDead()`
- kontroler: `UEHelpers.GetPlayerController()`, pawn: `pc.Pawn`, ekwipunek `pc.InventoryComponent`, uzycie przedmiotu `pc.InventoryController:UseItemFromInventory(bag, slot)`
- jedzenie/picie to `ItemData` klasy `/Script/Dominion.FoodItemData` i `/Script/Dominion.DrinkItemData` (modul gry nazywa sie **Dominion**)

**[FAKT]** HUD: trzy pierscienie survivalowe to widgety `WBP_SurvivalCore_Upkeep_Hydration / _Sustenance / _Endurance`,
w srodku `SegmentedRadialBar`, `Icon`, `RadialImage`, `SizeBox_1` z tekstami wartosci. Rune-UI buduje wlasne
pierscienie z Lua przez `StaticConstructObject` na klasach `/Script/UMG.Image / SizeBox / CanvasPanel / Overlay`,
tekstury PNG laduje `KismetRenderingLibrary:ImportFileAsTexture2D`. Czyli 4. pierscien "pecherz" obok trzech
istniejacych jest wykonalny bez paka. Uwaga: licencja Rune-UI zabrania kopiowania kodu - piszemy wlasny,
technika jest ogolna.

Mechanika licznika (jak w Palworld): wzrost z czasem + skok przy piciu (obserwacja wzrostu `CurrentHydration`
lub hook na `UseItemFromInventory` z `DrinkItemData`), mniejszy skok przy jedzeniu. Progi: spowolnienie,
komunikaty, wymuszona "ulga" z kara (np. obnizenie Rest/Endurance albo debuff).

**[DO SPRAWDZENIA]** nazwy: komponent ruchu i sposob ograniczenia predkosci (w UE5 standardowo
`CharacterMovementComponent.MaxWalkSpeed`, gra moze go nadpisywac co tick jak Palworld), montaze animacji
(np. emote "siedzenie"), system buffow/debuffow gry (jesli istnieje replikowany status "Tired"/"Wet" itp. - to
najlepszy kanal na efekt widoczny dla innych, analogicznie do UNKOTimer w Palworld).

## 3. Wylaczanie skrotem i w menu - REALNE

- Skrot: `RegisterKeyBind` (dziala tylko na kliencie, nie na serwerze dedykowanym). **[FAKT]**
- Menu: (a) wlasny panel UMG z Lua (SpellFramework i Rune-UI maja pelne przyklady: `UserWidget`,
  `CanvasPanel`, `Border`, `TextBlock`, `EditableTextBox`, fonty `/Game/UI/Fonts/Poppins-Regular_Font`),
  (b) wpis w istniejacym "Mod Menu" (Esc -> MODS) przez plik `modmenu.txt`, jak robi Rune-UI. **[FAKT]**
- Ustawienia per postac: plik `saved_<CharacterGuid>.txt` w folderze moda (wzor z AutoEat,
  `pc:GetCharacterGuid().InnerGuid`). **[FAKT]**

## 4. Toaleta jako budynek - REALNE przez RuneSchema

**[FAKT]** RuneSchema 1.0.2 (MIT, https://github.com/gh0sted5456-us/RuneSchema, przewodnik
https://gh0sted5456-us.github.io/RuneSchema) definiuje budynki z JSON:
`RuneSchema/mods/<Mod>/buildings/*.jsonc`, wpis z `"$Clone": "<sciezka do BUILDING_*>"`, `Properties`
(`DisplayName`, `Description`, `Category`, `DisplayIcon`, `BuildableActor`, `ConstructionXPOnBuild`),
`Requirements` (koszt: `{"ItemData": "/Game/Gameplay/Items/...", "Amount": n}`), `Overrides.Placement`
(`bCanOnlyBePlacedOnGround`, `SnappingModeOverride`), `Overrides.Shelter.InteractionRequirements`
(`InteractAnywhere` / `InteractInShelterOnly`), `Overrides.Health`, `"Unlock": true`,
`AddTo: {Collection, PageIndex}`. Mod "Buildable Mining Nodes" dodal tak 11 pozycji do menu budowania.

Dwa etapy:
1. **Bez modelu (MVP):** `$Clone` istniejacego Stolka (`Stool`, 2 Ash Plank) lub Krzesla, zmiana nazwy na
   "Wygodka"/"Latryna", opisu, kosztu (tanio: np. 2 deski + 1 kamien) i kategorii. Mesh zostaje stolkowy.
   Zero Unreala. Dla "ulga tylko w toalecie" Lua rozpoznaje aktora po nazwie klasy/`DisplayName` i dystansie.
2. **Z wlasnym modelem:** wymaga cooked PAK (sekcja 6). RuneSchema ladujemy pak z
   `RuneSchema/mods/<Mod>/paks/<Pkg>/` (.pak + .utoc + .ucas), `BuildableActor` wskazuje na Blueprint
   dziedziczacy po bazowym aktorze budowlanym gry, sciezki pod wlasnym rootem `/NeedsMod/...`.

**[DO SPRAWDZENIA]** czy RuneSchema ma pole wymaganego poziomu Construction (w przewodniku go nie ma, jest
tylko XP za budowe); czy postawiony klon zapisuje sie w savie (RuneSchema ma osobne strony SAVE-RECOVERY
i BUILDING-WORLD-POLICIES - nieprzeczytane); interakcja "siadz" jak na stolku - RuneSchema nie definiuje
interakcji innych niz schronienie, wiec klon stolka odziedziczy "siadz i odpoczywaj" z aktora stolka.
To jest pozadane: siedzenie na toalecie = ulga + lekki odpoczynek. W Lua wykrywamy stan "siedzi na aktorze
klasy X" (odpowiednik `GetCurrentAction` z Palworld; nazwa w Dragonwilds **[DO SPRAWDZENIA]**).

Ograniczenie **[FAKT]**: RuneSchema musi byc po obu stronach (klient i serwer) dla tresci gameplayowej;
niezgodnosc list budynkow blokuje stawianie (`RS-NET-003`). Na natywnym serwerze Linux RuneSchema jest
"not yet verified"; dziala na serwerze Windows pod Wine (patrz sekcja 7).

## 5. Czar wyczarowujacy toalete - REALNE, wzor istnieje w grze

**[FAKT]** Gra ma czar **Summon Shelter** (Construction 20, 10 Earth + 10 Astral, cooldown 15 s): stawia
namiot z lozkiem na plaskim terenie, kazdy moze w nim odpoczac, znika po uszkodzeniu, nie dziala w vaultach.
To jest dokladny pierwowzor: "Summon Privy" = klon Summon Shelter z podmienionym aktorem namiotu na aktora toalety.

**[FAKT]** SpellFramework (https://github.com/MichaelRyan2319/RSDragonwilds-SpellFramework) klonuje istniejacy
`USD_<Spell>` przez `StaticConstructObject`, klonuje jego `OwningPerk`, rejestruje w `UtilitySpellDataSubsystem`
(`InternalNameToDataMap`, `AssetNameToDataMap`, `NetIdToData`, `DataToNetIdMap`), dodaje kategorie do
`SpellBookScreen.SpellsList` (`SpellBookListEntryData`), wpina w `SpellcastingComponent.SelectedSpells`
+ `Client_NotifySelectedSpell`. Wykrywa rzucenie przez `NotifyOnNewObject("/Script/Dominion.DominionSpellActor")`.
Moduly czaru: `SpellModule_PlayMontage`, `SpellModule_Cast`, `SpellModule_CostItems`. Koszt w runach
`/Game/Gameplay/Items/Resources/Magic/ITEM_Rune_<Air|Water|Earth|Fire|Law|Nature|Astral|Essence>`.
Sciezki bazowych czarow: `/Game/Gameplay/UtilityMagic/PerkSpells/<Name>/USD_<Name>`.

Dwie drogi:
- A) Czar z SpellFramework z `base = "SummonShelter"` **[DO SPRAWDZENIA: sciezka USD_SummonShelter]** i
  wlasnym `OnCast`, ktory stawia toalete przez system budowania (funkcja stawiania **[DO SPRAWDZENIA]**;
  kandydaci: modul czaru odpowiedzialny za spawn namiotu, `BuildingComponent`/`BuildManager` na kontrolerze).
- B) Pelny klon `USD_SummonShelter` z podmiana w module spawnu referencji aktora namiotu na aktora toalety.
  Mniej kodu, wszystko robi gra (animacja, koszt, cooldown, replikacja spawnu u hosta).

Ograniczenia **[FAKT]**: SpellFramework dziala tylko u hosta swiata (`pawn:HasAuthority()`), nie na serwerze
dedykowanym i nie u dolaczajacych. Nie ma mechanizmu odblokowania (czar jest od razu dostepny; "odblokowanie"
trzeba zrobic samemu, np. po pierwszym postawieniu toalety z menu lub po poziomie Construction odczytanym
z `ProgressComponent`). Pamiec slotow w pliku lokalnym. Przy drodze B (czysty klon danych) warto sprawdzic,
czy klon widzi serwer - jesli nie, czar na serwerze dedykowanym wymaga tej samej rejestracji po stronie serwera.

## 6. Model 3D toalety - najprostsza droga

Kolejnosc od najtanszej:
1. **Reuzycie mesha gry** (0 h modelowania): klon stolka/krzesla/beczki. Mod "Custom Builder" wystawia 2400+
   istniejacych obiektow gry jako budowalne, wiec w grze sa tez propy wioskowe; warto przejrzec dump nazw
   (`SM_*`) pod katem wiadra, kubla, deski z dziura, kabiny. **[DO SPRAWDZENIA po instalacji UE4SS: dump
   obiektow lub FModel]**
2. **Darmowy asset CC0**: Quaternius "LowPoly Medieval Village Pack" (CC0, opengameart) i Kenney "Retro Medieval
   Kit" (CC0) - czy maja wychodek: niesprawdzone. Poly Pizza (filtr CC0) szukac "outhouse"/"privy". CGTrader
   i Sketchfab maja wychodki, ale licencje royalty-free, nie CC0 - do uzytku prywatnego wsrod znajomych OK,
   do publikacji nie.
3. **Modelowanie w Blenderze** (1-2 h dla low-poly): skrzynia z daszkiem, drzwi z serduszkiem, siedzisko.
   Styl gry jest stylizowany, wiec prosty model nie razi. Blender darmowy: `winget install BlenderFoundation.Blender`.

Niezaleznie od zrodla modelu, wprowadzenie go do gry to zawsze: **Unreal Engine 5.6** (Epic Games Launcher,
darmowy, ok. 40-60 GB) -> import FBX -> material -> Blueprint aktora budowlanego -> cook -> **retoc** pakuje
do .pak/.utoc/.ucas -> folder pakow RuneSchema. Gotowy pipeline z projektem UE i managerem buduje
"RSDW Custom Builds - Modder Kit" (Nexus 436; wymaga UE 5.6, retoc, Python 3, .NET 8; strona Nexus niedostepna
dla automatu - trzeba pobrac recznie w przegladarce). Analogiczny "Cosmetic Kit" (Nexus 806) ma "3D Starter Kit"
z Blendera. To jest najciezszy element calego projektu i jedyny, ktory wymaga duzej instalacji.

## 7. Serwer: wymuszenie instalacji moda - NIE ISTNIEJE natywnie

**[FAKT]** Gra nie ma mechanizmu pobierania modow z serwera. Jedyne zrodlo twierdzace inaczej (fan-wiki
runescapedragonwildswiki.wiki, "mods_whitelist.json", "hash check 1.0") jest wewnetrznie sprzeczne i
niepotwierdzone przez zadne inne zrodlo - traktowac jako nieprawde. Gra ma jedynie flage `ModDetection`
(skanuje foldery modow i raportuje serwer jako "modded"), bez pobierania.

Co da sie zrobic, od najmniej uciazliwego dla nietechnicznych:
1. **Jednorazowy instalator + autoaktualizacja (rekomendacja).** Maly `.exe` (jak RSence
   `DragonwildsTogether-Installer.exe`): znajduje gre przez Steam, instaluje UE4SS jesli brak, wklada moda,
   sprawdza SHA-256. Do tego w samym modzie Lua przy starcie gry: pobranie `version.json` z GitHub Releases i
   komunikat "jest nowa wersja, kliknij aktualizuj" (UE4SS Lua nie ma HTTP; aktualizacje robi towarzyszacy
   skrypt PowerShell/exe uruchamiany przez instalator lub skrot). Znajomy robi raz: pobierz exe, kliknij Dalej.
   Potem zero obslugi. To jest "paczka instalacyjna", ale sprowadzona do jednego klikniecia.
2. **CurseForge app**: po publikacji moda na CurseForge instalacja jednym kliknieciem w aplikacji, pod
   warunkiem wczesniej zainstalowanego UE4SS. Rune-UI ostrzega, ze CurseForge instalowal popsuta wersje UE4SS;
   stan aktualny **[DO SPRAWDZENIA]**.
3. **Dragonwilds Sync** (https://github.com/gh0sted5456-us/Dragonwilds-Sync): launcher, ktory synchronizuje
   mody miedzy hostem a dolaczajacymi (manifest + hash, TCP 27051, UDP 8422, wymaga port-forwardu). Kazdy
   gracz musi uzywac tego launchera. Projekt "Super Experimental", 0 gwiazdek, licencja niekomercyjna,
   portable bez instalatora, dokumentacja niespojna. Nie polecam dla nietechnicznych.
4. **Serwerowy "strażnik" (kick bez moda)**: mozliwy tylko z UE4SS na serwerze (sekcja 8). Klient z modem
   musialby zglosic sie serwerowi przez jakis kanal silnika (RSE-Server uzywa nieopisanego "engine message"),
   serwer kickuje gracza bez zgloszenia z komunikatem z linkiem. Technicznie niepewne (kanal **[DO SPRAWDZENIA]**),
   a i tak nie instaluje moda, tylko przypomina. Opcjonalne, na koniec.

## 8. Co da sie dodac na serwerze (dostep FTP)

Serwer dedykowany Jagexa to **build Linux** **[FAKT]**. Przez sam FTP mozna:
- wgrac **paki** do `RSDragonwilds/Content/Paks/~mods` (serwer laduje je przy starcie) - czyli dane
  (np. nadpisane/dodane BuildingPieceData, mesh toalety) tak, ale bez logiki Lua. **[FAKT]**
- NIE mozna uruchomic UE4SS, bo wymaga zmiany komendy startowej: Windows build pod Wine (hostingi
  Playertick, Wyrm Host oferuja to jako opcje; RSE-Server to gotowy Docker) albo **linuksowy fork UE4SS**
  (https://github.com/ocristopfer/RE-UE4SS, branch `linux`, release linux-v3 z 10 Oct 2026, test integracyjny
  Dragonwilds "pass"), ladowany przez `LD_PRELOAD=.../ue4ss/libUE4SS.so` plus `VTableLayout.ini`
  i `UE4SS_Signatures/` wygenerowane z `.sym` serwera. Dziala: `FindFirstOf`, `StaticFindObject`,
  `RegisterHook`, `ExecuteInGameThread`, `NotifyOnNewObject`; nie dziala: keybindy. **[FAKT wg autora forka]**
  Po kazdym patchu gry trzeba zregenerowac layouty.

Pytanie do wlasciciela serwera: **jaki hosting i czy panel pozwala zmienic komende startowa / zmienne
srodowiskowe (LD_PRELOAD) albo przelaczyc na build Windows+Wine?** Bez tego serwer jest tylko "pak-only".

Co daje UE4SS na serwerze (jesli sie uda):
- synchronizacja wskaznika miedzy graczami: serwer z autorytetem moze nadawac graczom stan widoczny dla
  wszystkich przez istniejace replikowane mechanizmy gry (buff/debuff, emote, montaz) - kanal **[DO SPRAWDZENIA]**;
  wlasnych replikowanych propertiesow z Lua nie da sie stworzyc. Przyklad z zycia: RSE-Transmog "relays looks
  between players; runs on dedicated servers" - czyli przekazywanie stanu miedzy graczami przez serwerowy mod
  Lua jest praktykowane.
- RuneSchema po stronie serwera (potrzebne, by klon toalety byl legalny dla wszystkich) - na Linuxie
  niezweryfikowane, na Windows+Wine dziala.
- "straznik" z sekcji 7 pkt 4.

Uzytkownik zaznaczyl, ze widocznosc stanow innych graczy nie jest konieczna - wiec serwerowe UE4SS to opcja
"nice to have", nie wymaganie. Licznik dziala lokalnie u kazdego gracza bez serwera.

## 9. Co dziala u dolaczajacego gracza bez niczego na serwerze (wariant minimalny)

| Funkcja | Klient-only (serwer vanilla Linux) |
|---|---|
| Licznik, HUD, spowolnienie, kara, skrot, menu | TAK |
| Jedzenie/picie podbija licznik | TAK (obserwacja wartosci komponentow) |
| Ulga przy stolku/krzesle/lozku (vanilla meble) | TAK - w wariancie minimalnym "toaleta" = dowolny stolek z tagiem? Nie; lepiej: ulga tylko przy meblu, ktorego klasa/nazwa to nasz klon |
| Klon toalety w menu budowania (RuneSchema) | tylko jesli serwer tez ma RuneSchema + definicje; inaczej RS-NET-003 |
| Czar Summon Privy | tylko host swiata (SpellFramework), nie na dedyku |

Wniosek: w wariancie "serwer vanilla przez FTP" pelna wersja z budynkiem i czarem nie zadziala. Fallback:
toaleta = oznaczony vanilla stolek (np. stolek postawiony w pomieszczeniu z tabliczka/znakiem albo stolek
"nazwany" przez gracza w menu moda: celujesz w stolek, klikasz "oznacz jako toalete", mod pamieta ID aktora).
To dziala wszedzie bez serwera. Warto to miec jako tryb awaryjny.

## 10. Ryzyka

1. Wersja UE4SS (3.0.1 vs 4.0.0) i build gry 27268064 nowszy niz te, na ktorych powstaly mody wzorcowe
   (26162923, CL-269512). Nazwy klas moga sie roznic. Pierwszy krok = dump i weryfikacja.
2. Gra aktualizuje sie czesto (1.1 z 8 Dec 2026); kazdy patch moze zlamac UE4SS, RuneSchema, forka Linux.
3. Pipeline modelu (UE 5.6 + retoc) jest czasochlonny i wymaga Modder Kit z Nexusa (logowanie w przegladarce).
4. Crash-safety: tak jak w Palworld, kazde dotkniecie UObject tylko na watku gry (`ExecuteInGameThread` /
   `LoopInGameThreadWithDelay`); hooki `RegisterHook` moga przyjsc z worker-threada.
5. Jagex Guidelines: brak komercji, nie nadpisujemy plikow gry (paki tylko w folderach modow).

## Zrodla
- AutoEat: https://github.com/MichaelRyan2319/RSDragonwilds-AutoEat
- SpellFramework: https://github.com/MichaelRyan2319/RSDragonwilds-SpellFramework (+ AccioSpell)
- Rune-UI: https://github.com/ivajev/Rune-UI
- RuneSchema: https://github.com/gh0sted5456-us/RuneSchema , https://gh0sted5456-us.github.io/RuneSchema
- Summon Shelter: https://dragonwilds.runescape.wiki/w/Summon_Shelter , Rest: https://dragonwilds.runescape.wiki/w/Rest
- Modder Kit: https://www.nexusmods.com/runescapedragonwilds/mods/436 ; Custom Builder: .../mods/531 ; Mining Nodes: .../mods/819 ; Cosmetic Kit: .../mods/806 ; UE4SS: .../mods/4
- Linux UE4SS: https://github.com/ocristopfer/RE-UE4SS/releases/tag/linux-v3 , https://github.com/ocristopfer/ue4ss-mods
- Windows server pod Wine: https://github.com/kevinw9092/RSE-Server
- Dragonwilds Sync: https://github.com/gh0sted5456-us/Dragonwilds-Sync
- RSence installer (wzor instalatora): https://www.rsence.com/
- ServerKit (ModDetection, LD_PRELOAD): https://github.com/BirdRa1n/DragonwildsServerKit
- Hostingi: https://playertick.com/guides/runescape-dragonwilds/runescape-dragonwilds-server-mods-how-to-install-ue4ss-mods , https://runonflux.com/games/dragonwilds/guides/install-mods
- CurseForge: https://blog.curseforge.com/how-to-mod-runescape-dragonwilds/ , https://blog.curseforge.com/curseforge-october-newsletter-runescape-is-getting-official-mod-support/
