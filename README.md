# NeedsMod - pecherz dla RuneScape: Dragonwilds

Mod UE4SS (Lua) dodajacy czwarty wskaznik "pecherz" obok nawodnienia, sytosci i odpoczynku, oraz pak z assetami
z budynkiem "Toaleta" i czarem "Przywolaj Toalete". Port moda NeedsMod z Palworld. Dokumenty: `PLAN.md` (plan pierwotny),
`PLAN-SERWER.md` (plan aktualny: pak + serwer), `ANALIZA.md` (analiza), `NOTES.md` (co sprawdzono w grze, nazwy klas, build).

## Co robi

- Licznik 0-100 rosnie z czasem (domyslnie ~40 min do pelna) i skacze po piciu (+25% wypitego) i jedzeniu (+10%).
- Progi: 70 lekkie spowolnienie (85% predkosci), 85 ciezkie (60%) + brak sprintu + zmeczenie (mniejsza max stamina,
  ten sam efekt co przy niskim odpoczynku), 95 dodatkowo brak skoku, ostrzezenie i pulsowanie pierscienia.
- 100: auto-ulga z kara - 4 s blokady ruchu, stamina do zera i -15 odpoczynku (Endurance); na serwerze dedykowanym
  klient nie moze zmienic odpoczynku, wtedy zamiast tego zmeczenie przez 90 s. Mozna wylaczyc (CTRL+3).
- Ulga tylko na toalecie: usiadz na Toalecie (budynek z paka, kategoria komfort, model: otwarta beczka) albo na meblu
  oznaczonym klawiszem Insert, albo stan obok i nacisnij F10. Po 1,5 s licznik spada 10/s (pelny ~10 s); wstanie przerywa.
  Na koncu +5 odpoczynku. Ponizej 10 na liczniku: "Nie musze jeszcze."
- Czar "Przywolaj Toalete" (klon Summon Shelter w paku: te same runy i odnowienie) stawia tymczasowa Toalete;
  postac na niej siada. Czar wymaga odblokowania jak Summon Shelter (perk); patrz "Czar na serwerze" nizej.
- Stan licznika i oznaczone toalety zapisuja sie per postac (`NeedsMod/Saved/<guid>.txt`), ustawienia w `NeedsMod/settings.txt`.

## Klawisze

| Klawisz | Dzialanie |
|---|---|
| F6 | wlacz / wylacz caly mod |
| F7 | panel ustawien (tekst pod pierscieniem) |
| F8 | pokaz wartosc licznika |
| F9 | diagnostyka do `NeedsMod/probe_*.txt` (dla dewelopera) |
| F10 | skorzystaj z toalety obok (bez siadania) |
| Insert | oznacz / odznacz celowany mebel jako toalete |
| CTRL+1..4 | pierscien / spowolnienie / auto-ulga / komunikaty gry |
| CTRL+5 | tempo 0.5x, 1x, 2x, 4x |
| CTRL+6 | kara staminy (zmeczenie) wl/wyl |
| CTRL+7 | diagnostyka paka do logu (siatki toalety, czar) + odblokowanie czaru u hosta |
| CTRL+F8 | reczna ulga - wylaczona (`DEBUG_KEYS = true` w `config.lua` wlacza) |
| CTRL+F9 | +15 do licznika (debug) |

## Instalacja (reczna, na czas testow)

1. UE4SS 4.0.0 w `RSDragonwilds\Binaries\Win64\` (`dwmapi.dll` + folder `ue4ss`). RuneSchema NIE jest potrzebne
   (deploy wylacza je, bo blokuje budowanie na serwerze dedykowanym).
2. `powershell -ExecutionPolicy Bypass -File deploy.ps1` - kopiuje `NeedsMod` do `ue4ss\Mods`, dopisuje `NeedsMod : 1`
   do `mods.txt`. Mozna uruchamiac przy wlaczonej grze; CTRL+R w grze przeladowuje skrypty.
3. Pak: 3 pliki `zzz_NeedsMod_P.{pak,utoc,ucas}` z `work/out` do `RSDragonwilds\Content\Paks\~mods\` przy ZAMKNIETEJ grze.
4. Bez paka mod dziala w trybie awaryjnym: brak budynku i czaru, toaleta = dowolny mebel oznaczony klawiszem Insert.

Instalator jednoklikowy dla znajomych: Faza S4 w `PLAN-SERWER.md` (nie zrobiona).

## Pak z assetami (toaleta + czar)

`python -I tools/build_server_mod.py --pack` buduje assety (klon stolka/aktora/DerivedData, czar, wizualizator, rejestr)
i pakuje do `work/out` (klient), `work/out_server` (serwer Linux 4netplayers) i `work/out_server_win` (lokalny serwer
Windows). Rejestry serwerow: `work/server_pak` (z FTP) i `work/server_win_pak` (`tools/pakread.py`). Szczegoly w `NOTES.md`.

## Lokalny serwer dedykowany (testy przed 4netplayers)

`D:\DragonwildsServer` (SteamCMD app 4019830). `tools/local_server/install_mod.ps1` kopiuje pak z `work/out_server_win` do `~mods`
serwera i wgrywa `DedicatedServer.ini`; `tools/local_server/start.ps1` uruchamia serwer. Klient: Direct IP 127.0.0.1:7777.

## Postac a serwer bez paka

Postac, ktora uzyla Toalety albo czaru, ma ich identyfikatory w `Saved/SaveCharacters/<nazwa>.json` i serwer BEZ paka
odrzuca ja ("corrupted world save", w logu `CharCantLoad`). Przed wejsciem na taki serwer, przy zamknietej grze:
`python -I tools/clean_character.py "%LOCALAPPDATA%\RSDragonwilds\Saved\SaveCharacters\<nazwa>.json" --apply` (robi kopie).
Albo testuj moda osobna postacia.

## Czar na serwerze

Czar jest w paku po stronie serwera (47 czarow w logu), ale odblokowanie czaru to stan postaci. Na serwerze dedykowanym
CTRL+7 nie odblokowuje (nie jestesmy hostem); postac, ktora odblokowala czar solo (CTRL+7 w sesji solo), ma go tez na
serwerze. Otwarte: odblokowanie bez sesji solo (np. podpiecie pod perk, ktory gracz i tak kupuje).

## Stan prac (2026-12-14)

- Dziala u klienta i na lokalnym serwerze dedykowanym: licznik, HUD, spowolnienie, budynek Toaleta, czar, ulga 10/s.
- Pak v6 (siedzenie na beczce z czaru), Lua 0.2.0 (ulga stopniowa, bez recznej ulgi, bez RuneSchema).
- Nastepne: S3 (pak na 4netplayers - tylko za zgoda), S4 instalator. Stare pliki RuneSchema i `spell.lua`: `work/old_runeschema/`.
