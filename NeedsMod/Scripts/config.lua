-- NeedsMod (Dragonwilds) - konfiguracja. Kazda stala i kazda nazwa klasy/sciezki gry jest tutaj.
-- Pozostale moduly tylko czytaja ten plik. Nazwy gry lamia sie przy patchach - poprawiaj tu, nie w kodzie.
local C = {}

C.VERSION = "0.2.0"
C.DEBUG = false            -- gadatliwe logi (wartosc licznika co tick, diagnostyka HUD)
C.LOG_PREFIX = "[NeedsMod]"

-- === Klawisze (nazwy z tabeli Key UE4SS) ===
C.KEYS = {
    ToggleMod      = Key.F6,   -- wlacz / wylacz caly mod
    TogglePanel    = Key.F7,   -- panel ustawien (lista opcji + skroty)
    ShowValue      = Key.F8,   -- komunikat z dokladna wartoscia
    Probe          = Key.F9,   -- zapis diagnostyki do NeedsMod/probe_*.txt (Faza 0/2/3)
    UseToilet      = Key.F10,  -- skorzystaj z toalety w poblizu (deploy.ps1 wylacza ConsoleEnabler UE4SS, ktory otwieral nim konsole; F11 = tryb okienkowy gry)
    MarkToilet     = Key.INSERT,  -- oznacz / odznacz celowany mebel jako toalete (tryb awaryjny)
}
-- Skroty z CTRL: przelaczniki ustawien (dzialaja zawsze, panel F7 tylko pokazuje stan).
C.KEYS_CTRL = {
    ToggleRing     = Key.ONE,   -- CTRL+1 pierscien w HUD
    ToggleSlow     = Key.TWO,   -- CTRL+2 spowolnienie
    ToggleAuto     = Key.THREE, -- CTRL+3 auto-ulga z kara
    ToggleNotify   = Key.FOUR,  -- CTRL+4 komunikaty gry (oprocz wlasnego paska)
    CycleRate      = Key.FIVE,  -- CTRL+5 tempo (0.5x / 1x / 2x / 4x)
    ToggleFatigue  = Key.SIX,   -- CTRL+6 kara staminy (zmeczenie jak przy niskim odpoczynku)
    DiagPak        = Key.SEVEN, -- CTRL+7 diagnostyka paka: czy toaleta istnieje / odblokowana (awaryjnie odblokowuje)
    DebugRelief    = Key.F8,    -- CTRL+F8 reczna ulga (debug)
    DebugIncrease  = Key.F9,    -- CTRL+F9 +15 do licznika (debug)
}

-- === Licznik ===
C.METER_MAX = 100
C.TICK_SECONDS = 1.0
C.RISE_PER_MINUTE = 2.5         -- naturalny wzrost (100 = ~40 min realnego czasu przy 1x)
C.RATE_STEPS = { 0.5, 1.0, 2.0, 4.0 }
C.DRINK_FACTOR = 0.25           -- +25% z procentu nawodnienia odzyskanego jednym lykiem
C.EAT_FACTOR = 0.10             -- +10% z procentu sytosci
C.DELTA_MIN_PERCENT = 1.0       -- mniejsze skoki statystyk ignorujemy (szum regeneracji)
-- Progi: SlowMultiplier = predkosc; BlockSprint/BlockJump = blokady wejscia (dzialaja tez jako klient serwera);
-- Fatigue = efekt zmeczenia gry (mniejsza max stamina) - patrz FATIGUE_GE_SUBSTRINGS.
C.THRESHOLDS = {
    { Value = 70,  Name = "light", SlowMultiplier = 0.85, BlockSprint = false, BlockJump = false, Fatigue = false, Message = "Przydalaby sie toaleta..." },
    { Value = 85,  Name = "heavy", SlowMultiplier = 0.60, BlockSprint = true,  BlockJump = false, Fatigue = true,  Message = "Musze isc, i to szybko!" },
    { Value = 95,  Name = "warn",  SlowMultiplier = 0.60, BlockSprint = true,  BlockJump = true,  Fatigue = true,  Message = "Zaraz nie wytrzymam!" },
}
C.FULL_MESSAGE = "Nie wytrzymalem..."
C.AFTER_AUTO_MESSAGE = "Ulzylo, ale to bylo zenujace. (-%d odpoczynku)"
C.AFTER_AUTO_FATIGUE_MESSAGE = "Ulzylo, ale to bylo zenujace. (zmeczenie przez %d s)"
C.RELIEVED_MESSAGE = "Co za ulga."
C.TOILET_RELIEVED_MESSAGE = "Co za ulga. (+%d odpoczynku)"
C.TOILET_START_MESSAGE = "Ulga..."
C.TOILET_INTERRUPTED_MESSAGE = "Przerwane."
C.NO_MANUAL_RELIEF_MESSAGE = "Ulga tylko na toalecie."

-- === Auto-ulga (kara) ===
C.AUTO_FREEZE_SECONDS = 4.0
C.AUTO_ENDURANCE_PENALTY = 15
C.AUTO_FATIGUE_SECONDS = 90         -- gdy serwer nie przyjmie zmiany odpoczynku (klient serwera dedykowanego): zmeczenie na ten czas
-- Ktore efekty z EnduranceComponent.EnduranceEffectLevels (zmeczenie gry) pozyczamy jako kare; dopasowanie po nazwie obiektu.
C.FATIGUE_GE_SUBSTRINGS = { "ModifyMaxStamina" }
C.RELIEF_COOLDOWN_SECONDS = 5.0

-- === Toaleta ===
C.TOILET_POLL_SECONDS = 1.0
C.TOILET_RELIEF_DELAY_SECONDS = 1.5
C.TOILET_MIN_METER = 10
C.TOILET_ENDURANCE_BONUS = 5
C.TOILET_RELIEF_RATE_PER_SECOND = 10  -- ulga trwa: licznik spada tyle na sekunde (pelne oproznienie ~10 s)
C.RELIEF_TICK_SECONDS = 0.5
C.DEBUG_KEYS = false                  -- CTRL+F8 (reczna ulga poza toaleta) tylko gdy true
C.TOILET_USE_RANGE_CM = 250      -- F10: maks. odleglosc od toalety
-- Dopasowanie po pelnej nazwie BuildingPieceData albo DisplayName (bez wielkosci liter).
C.TOILET_NAME_SUBSTRINGS = { "privy", "toaleta", "wygodka", "latryna", "ustep", "toilet" }
-- Namiot z czaru Summon Shelter liczy sie jako toaleta (plan awaryjny, gdy czar "Przywolaj Toalete" nie dziala,
-- np. na niezmodowanym serwerze dedykowanym). Nazwy aktorow do rozpoznania namiotu.
C.TOILET_SHELTER_COUNTS = false
C.TOILET_SHELTER_SUBSTRINGS = { "shelter", "tent", "namiot" }

-- === HUD ===
C.HUD_RING_SIZE = 68
C.HUD_REFRESH_SECONDS = 0.5
C.HUD_REBUILD_RETRY_SECONDS = 3.0
C.HUD_MESSAGE_SECONDS = 4.0
C.HUD_ICON_FILE = "Art/icon_bladder.png"
C.HUD_COLORS = {                 -- {prog, {R,G,B}} - interpolacja po wartosci licznika
    { 0,   { 0.95, 0.85, 0.35 } },
    { 70,  { 0.95, 0.55, 0.15 } },
    { 100, { 0.90, 0.15, 0.10 } },
}
C.HUD_PULSE_FROM = 95
-- Kandydaci na nazwe parametru wypelnienia w materiale pierscienia (sprawdzane w kolejnosci, probe F9 loguje prawdziwa liste).
C.HUD_FILL_PARAM_CANDIDATES = { "Percent", "Progress", "Fill", "FillAmount", "Alpha", "Value", "Amount", "Percentage" }
C.HUD_FILL_PARAM_OVERRIDE = nil  -- wpisz nazwe z probe, jesli automat wybierze zla
C.HUD_FILL_REVERSED = false      -- true, jesli pierscien rosnie w zla strone

-- === Powiadomienia gry (oprocz wlasnego paska w HUD) ===
C.GAME_NOTIFY_ENABLED_DEFAULT = true
C.GAME_NOTIFY_TAG = "Notification.Text"   -- nieznany prawdziwy tag; pusty/zly tag = brak komunikatu gry (pasek HUD dziala zawsze)

-- Budynek "Toaleta" i czar "Przywolaj Toalete" sa w paku z assetami (tools/build_server_mod.py); gra stawia je sama,
-- Lua tylko rozpoznaje toalete po nazwie (TOILET_NAME_SUBSTRINGS) albo po oznaczeniu klawiszem Insert.

-- === Ruch ===
-- "input" = MaxAcceleration + MovementSpeedMultiplier (jedyny sposob, ktory serwer dedykowany akceptuje - szczegoly w movement.lua),
-- "multiplier" = sam MovementSpeedMultiplier (singleplayer/host), "legacy" = MaxWalkSpeed.
C.MOVEMENT_MODE = "input"
C.MOVEMENT_REAPPLY_SECONDS = 0.1
C.MOVEMENT_LOG_SECONDS = 5          -- w czasie spowolnienia: log wartosci + realnej predkosci

-- === Nazwy gry ===
C.PATHS = {
    PlayerCharacterClass = "/Script/Dominion.DominionPlayerCharacter",
    ClientRestart        = "/Script/Engine.PlayerController:ClientRestart",
    UpkeepWidgetClass    = "WBP_SurvivalCore_Upkeep_C",
    UpkeepContainer      = "HorizontalBox_1",
    UpkeepHydration      = "WBP_SurvivalCore_Upkeep_Hydration",
    UpkeepSustenance     = "WBP_SurvivalCore_Upkeep_Sustenance",
    UpkeepEndurance      = "WBP_SurvivalCore_Upkeep_Endurance",
    KismetRendering      = "/Script/Engine.Default__KismetRenderingLibrary",
    KismetMaterial       = "/Script/Engine.Default__KismetMaterialLibrary",
    KismetSystem         = "/Script/Engine.Default__KismetSystemLibrary",
    UMG = {
        SizeBox = "/Script/UMG.SizeBox", Overlay = "/Script/UMG.Overlay", Image = "/Script/UMG.Image",
        TextBlock = "/Script/UMG.TextBlock", VerticalBox = "/Script/UMG.VerticalBox", ProgressBar = "/Script/UMG.ProgressBar",
        Border = "/Script/UMG.Border",
    },
    -- tylko diagnostyka F9 (probe.lua): wzorce, z ktorych sklonowano toalete i czar
    StoolPieceData       = "/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Interior_Stool.BUILDPIECE_Interior_Stool",
    SummonShelterSpell   = "/Game/Gameplay/UtilityMagic/PerkSpells/SummonShelter/USD_SummonShelter.USD_SummonShelter",
    PlainObjectClass     = "/Script/CoreUObject.Object",   -- obiekt-klucz dla inhibitorow sprintu/skoku
}

C.SETTINGS_DEFAULT = {
    Enabled = true, ShowRing = true, Slow = true, AutoRelief = true, GameNotify = C.GAME_NOTIFY_ENABLED_DEFAULT, RateIndex = 2,
    Fatigue = true,
}

return C
