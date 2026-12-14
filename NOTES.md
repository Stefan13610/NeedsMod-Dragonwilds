# NeedsMod (Dragonwilds) - notatki inzynierskie

Co sprawdzono, co dziala, co nie. Data + build gry przy kazdym wpisie. Czytaj przed zmiana wywolan silnika.

## Srodowisko (2026-12-13, Steam buildid 27268064, UE 5.6.1, CL 269512 "dominion+hotfix")

- **UE4SS 4.0.0** (GitHub `UE4SS-RE/RE-UE4SS`, release v4.0.0 z 2026-11-12, plik `UE4SS_v4.0.0.zip`) rozpakowane
  do `RSDragonwilds\Binaries\Win64\` (`dwmapi.dll` + folder `ue4ss`). Start gry z 4.0.0: OK, brak "Fatal Error",
  dotarlo do menu glownego z RuneSchema wlaczonym. Nexus nie byl potrzebny.
- `UE4SS-settings.ini`: `GuiConsoleEnabled = 1`, `GuiConsoleVisible = 0` (Ctrl+O otwiera GUI), reszta domyslna.
  `bUseUObjectArrayCache = false` jest domyslne w 4.0.0.
- **RuneSchema 1.0.2** (GitHub release `RuneSchema-1.0.2-Manual-Steam.zip`) w `ue4ss\Mods\RuneSchema`, `mods.txt`
  ma `RuneSchema : 1` i `NeedsMod : 1` (wpisane przed `Keybinds : 1`). RuneSchema przy pierwszym starcie wygenerowalo
  mapping `RSDragonwilds-5.6.1-269512+++dominion+hotfix-30afe5ff.usmap` i uruchomilo Helpy.exe (overlay F2).
- Lua API 4.0.0, ktore wykorzystujemy: `LoopInGameThreadWithDelay(ms, fn)` / `ExecuteInGameThreadWithDelay` /
  `CancelDelayedAction(handle)` - timery na watku gry (zastepuja scheduler z Palworld). `RegisterHook` na `/Script/`
  = pre-hook, na BP = post-hook. `DumpAllObjects()`, `GenerateSDK()` (CXXHeaderDump), `DumpUSMAP()` dostepne z Lua.
- `AssetRegistry.bin` gry lezy **w paku** (`../../../RSDragonwilds/AssetRegistry.bin`), nie luzem; retoc `list`
  na `RSDragonwilds-Windows.utoc` nie daje sciezek (indeks katalogu pusty). Sciezki assetow bierzemy z dumpu w grze.
- Dumpy (folder `dumps/`, nie commitowac): `menu_objects.txt`, `menu_classes.txt`, `menu_data.txt`,
  `preload_result.txt`, `UE4SS_ObjectDump.txt` (Win64), `CXXHeaderDump/` (Win64) - robione modem jednorazowym
  `NeedsModDump` (usunac z Mods po Fazie 0).

## Nazwy potwierdzone w kodzie cudzych modow (AutoEat, SpellFramework, Rune-UI; nie kopiowac kodu)

- `pawn.SustenanceComponent.CurrentSustenance/CurrentMaxSustenance`, `pawn.HydrationComponent.CurrentHydration/
  CurrentMaxHydration`, `pawn.HealthComponent:IsDead()`, `pc.InventoryComponent` (nil na ekranie tytulowym - test
  "jestem w swiecie"), `pc:GetCharacterGuid().InnerGuid` (A,B,C,D) -> klucz pliku `saved_<guid>.txt`.
- Klasa gracza: `/Script/Dominion.DominionPlayerCharacter`. Modul gry: `Dominion`.
- HUD: kontener pierscieni ma propertiesy `WBP_SurvivalCore_Upkeep_Hydration/_Sustenance/_Endurance`; w kazdym
  `WidgetTree.RootWidget` -> `SegmentedRadialBar` (68 px) z `Icon` i `RadialImage`, teksty w `SizeBox_1`,
  `TextBackground`, `UpkeepBuffDivider`. Ikony: `/Game/Art/UI/HUD/Survival_Core/Upkeep/T_Icon_Upkeep_*`.
  Fonty: `/Game/UI/Fonts/Poppins-Regular_Font`, `/Game/UI/Fonts/Amiri-Regular_Font`.
  Widgety z Lua: `StaticConstructObject(StaticFindObject("/Script/UMG.<Cls>"), WidgetTree, FName(unikalna))`,
  `AddChildToOverlay/AddChildToHorizontalBox/AddChildToVerticalBox`, `SetBrushFromTexture`, tekstury z PNG przez
  `KismetRenderingLibrary:ImportFileAsTexture2D(outer, sciezka)` - tekstura musi byc trzymana przez widget
  (trzymana tylko w Lua = GC = crash wg Rune-UI). Po `PlayerController:ClientRestart` gra odbudowuje HUD -
  porzucic wszystkie uchwyty (crash po respawnie wg Rune-UI, 27-09-2026).
- `StaticConstructObject` z nazwa juz zajeta w outerze zwraca nic -> zawsze unikalna nazwa (`NM_<x>_<os.time()>_<n>`).
- Powiadomienia gry: `WBP_PlayerUpkeepNotification_Item_C`, `WBP_EnvAndPlayerStatus_Item_C`,
  `WBP_PrimaryNotificationQueue_Item_C` (kandydaci na toast; SpellFramework ma wlasny `sf.Toast`).
- Buffy: `WBP_HUD_StatusEffectListEntry_C.StatusEffectData`, listy `HydrationBuffListView/SustenanceBuffListView/
  PotionBuffListView`; ID np. `STATUS_EFFECT_Cosiness`, `STATUS_EFFECT_Sheltered`, `STATUS_EFFECT_WellRested`.
- Aktorzy budynkow: `BP_BaseBuilding_<Nazwa>_C` (np. `BP_BaseBuilding_BedRoll_C` w logu gry). Dane budynkow:
  `/Game/Gameplay/BaseBuilding_New/BuildingPieces/Decorations/<Grupa>/DA_BaseBuilding_Decoration_<Grupa>_<Nazwa>`
  (z przykladu RuneSchema), tabela stabilnosci `/Game/Gameplay/BaseBuilding_New/DT_StabilityProfile`.
- Czary: `/Game/Gameplay/UtilityMagic/PerkSpells/SummonShelter/USD_SummonShelter.USD_SummonShelter` (potwierdzone
  w dokumentacji RuneSchema), runy `/Game/Gameplay/Items/Resources/Magic/ITEM_Rune_<Air|Water|Earth|Fire|Law|
  Nature|Astral|Essence>` (SpellFramework) albo `/Game/Gameplay/Items/Runes/ITEM_Rune_Air` (dokumentacja
  RuneSchema) - **sprawdzic w dumpie, ktora sciezka istnieje**.

## RuneSchema - co daje bez Unreala

- `RuneSchema/mods/NeedsMod/buildings/*.jsonc`: `$Clone` istniejacego `BuildingPieceData` + `Properties`
  (`DisplayName`, `Description`, `Category`, `DisplayIcon`, `PieceTag`, `ConstructionXPOnBuild`), `Requirements`,
  `Overrides.Placement`, `Unlock`, `AddTo`. Overrides `Shelter/Health/Snapping` wymagaja wlasnego `BuildableActor`
  (cooked) - w MVP ich nie uzywamy.
- `RuneSchema/mods/NeedsMod/spells/*.jsonc`: `NewSpells.<Id>` z `Template` = USD_SummonShelter klonuje moduly
  czaru (w tym spawn namiotu). Zeby postawic toalete zamiast namiotu: `ReplaceModules`/`SpawnActor` z klasa
  aktora budynku albo `BlueprintGraphClass`. Ktory modul USD_SummonShelter stawia namiot - **z dumpu**.
  `Unlock: {Skill, Level}` tworzy perk i wpis w Spellbooku; `NeedsUnlocking: false` = od razu dostepny.
  Wlaczenie logow: `settings.ini` `[loaderLogging] spells = true`, `buildings = true`.
- Wszystko z RuneSchema musi byc po obu stronach (klient + serwer); niezgodnosc = RS-NET-003.

## Threading (jak w Palworld)

- Wszystko, co dotyka UObject, na watku gry: `LoopInGameThreadWithDelay` / `ExecuteInGameThread`. Keybindy
  owijac w `ExecuteInGameThread`. Hooki `RegisterHook` przychodza na watku gry. `LoadAsset` tylko z watku gry.

## Faza 0 - wyniki weryfikacji z dumpu (2026-12-13, buildid 27268064)

Zrodlo: `dumps/CXXHeaderDump/Dominion.hpp`, `UMG.hpp`, `Engine.hpp`, `dumps/menu_objects.txt`. Uwaga: `UE4SS_ObjectDump.txt`
w 4.0.0 zawiera tylko naglowki obiektow (bez wartosci propertiesow) - wartosci (np. `BuildableActor` stolka, parametr
materialu pierscienia) czytamy w grze klawiszem probe (F9 w NeedsMod -> `NeedsMod/probe_*.txt`).

### Potrzeby gracza (komponenty na `ADominionPlayerCharacter`)
- `pawn.HydrationComponent` (`UHydrationComponent : USurvivalStatComponent`): `CurrentHydration`, `CurrentMaxHydration`,
  `DecayRatePerHour`, `AddHydration(float HydrationToAdd, float DecayBufferToAdd)`, `OnRep_CurrentHydration(Previous)`.
- `pawn.SustenanceComponent`: `CurrentSustenance`, `CurrentMaxSustenance`, `AddSustenance(float, float)`.
- `pawn.EnduranceComponent` (`UEnduranceComponent`): `CurrentEndurance`, `MaxEndurance`, `AddEndurance(float EnduranceToAdd,
  float DecayBufferToAdd)` -> **kara za auto-ulge = `AddEndurance(-15, 0)`**, `HandleFullyRested()`.
- `USurvivalStatComponent` (baza): `BP_PauseDrain(LockerObj, bPause)`, `BP_ForceSetSurvivalStat(LockerObj, Value, bForce)`,
  `BP_ReleaseForcedSurvivalStat(LockerObj, bForce)`.
- `pawn.HealthComponent` (`UPlayerHealthComponent`): `IsDead()`, `OnDeathDynamic`.
- `pawn.GameplayEffectsComponent` (`UDominionGameplayEffectsComponent`): `GameplayTags` (FGameplayTagContainer), `InstantiateGameplayEffect(
  DataClass, InstigatingGE, bForceNew)`, `ApplyGameplayEffect(...)`, `BP_RemoveAllGameplayEffectsWithData(DataClass)`. Statusy
  (`UDominionStatusEffectData`): `STATUS_EFFECT_{Bleeding,Sheltered,Shocked,Encumbered,Poisoned,OverEating,Cold,Cosiness,SoulRIft,
  SoulScourge,Prayer,Burning}` - gra nie ma "Wetness"; kara = odpoczynek -15 + blokada ruchu (bez statusu).
- `pawn.FoodComponent`: `ActiveFoodSlots` (TArray<FActiveFood>) - lista aktywnych potraw (nieuzywane).

### Ruch
- `pawn:GetDominionMovementComponent()` / `pawn.CharacterMovement` -> `UDominionMovementComponent : UCharacterMovementComponent`:
  `MovementSpeedMultiplier` (float), `CombatModeMovementSpeedMultiplier`, `GameplayTagToSlowDownMap` (TMap<FGameplayTag,float>),
  `FreezeCharacter(const UObject* LockerObject)` / `UnFreezeCharacter(LockerObject)` (-> **blokada ruchu przy auto-uldze**),
  `IsCharacterFrozen()`, atrybuty `RunSpeedAttributeClass`, `MovemementSpeedMultiplierAttributeClass` (predkosc moze byc liczona
  z atrybutu - czy `MovementSpeedMultiplier` jest nadpisywany co tick: **do sprawdzenia w grze**, fallback `MaxWalkSpeed`).

### HUD (potwierdzone w `WBP_*.hpp` i drzewie widgetow)
- `WBP_HUD_PlayerVitalsBars_C` (`UPlayerVitalsWidget`) -> `WBP_SurvivalCore_Upkeep` (`WBP_SurvivalCore_Upkeep_C : USurvivalCoreUpkeep`).
- `WBP_SurvivalCore_Upkeep_C.WidgetTree.HorizontalBox_1` = **kontener, w ktorym leza trzy pierscienie** (`WBP_SurvivalCore_Upkeep_Hydration`,
  `_Sustenance`, `_Endurance`, klasa `WBP_SurvivalCore_Upkeep_RadialBase_C : USurvivalCoreUpkeepRadialBase`) + `VFX_Warning_*`
  (`UNiagaraSystemWidget`), `SizeBox`, `SizeBox_1`, `SizeBox_74`, `Overlay_1`, `TextBackground`, `UpkeepBuffDivider`, listy buffow.
  Czwarty pierscien: `HorizontalBox_1:AddChild(widget)` (UPanelWidget::AddChild jest BlueprintCallable) albo `AddChildToHorizontalBox`.
- `USurvivalCoreUpkeepRadialBase`: `RadialType` (EUpkeepRadialType: Hydration=0, Sustenance=1, Endurance=2), `UpkeepIconTexture`,
  `RadialData` (`USegmentRadialWidgetData`: `IconTexture`, `SegmentedRadialStates[] {Threshold, FillColor, FillBlockedColor, IconColor,
  BackgroundTexture}`; assety `/Game/UI/HUD/VitalsBars/SurvivalCore/Upkeep/Data/DA_SegmentedRadial{Hydration,Sustenance,Endurance}Data`),
  `SegmentedRadialBar` (`USegmentedRadialWidget`), `CurrentValueText`, `MaxValueText` (`UDomTextBlock`), `CurrentUpkeepValue`,
  `OnUIUpdated(float)`. Drzewo: `Overlay_19`, `VerticalBox_96`, `HorizontalBox_29`, `SizeBox_1`, `Separator`.
- `USegmentedRadialWidget` (`WBP_SegmentedRadialBar_C`): `Background`, `Icon`, `RadialImage`, `RadialBlockedImage` (UImage),
  `RadialImageDynamicMaterial`, `RadialBlockedImageDynamicMaterial` (UMaterialInstanceDynamic). Material pierscienia:
  `/Game/Materials/UI/RadialProgress/MI_UI_ReverseRadialFill_Upkeep` (parent `M_UI_ReverseRadialFill`), tekstury
  `/Game/Art/UI/HUD/Survival_Core/Upkeep/T_Upkeep_RadialFill`, `T_Upkeep_0`, `T_Icon_Upkeep_Text_Bg`, `T_Divider`.
  **Nazwa parametru skalarnego wypelnienia nieznana** - mod czyta `ScalarParameterValues` zywego MID i wybiera (probe F9 loguje).
- UMG z Lua (UMG.hpp): `PanelWidget:AddChild/RemoveChild`, `Image:SetBrushFromTexture(Texture, bMatchSize)`, `SetBrushFromMaterial`,
  `SetColorAndOpacity(FLinearColor)`, `ProgressBar:SetPercent/SetFillColorAndOpacity`, `SizeBox:SetWidthOverride/SetHeightOverride`,
  `TextBlock:SetText(FText)/SetFont/SetJustification`, `Widget:SetVisibility(ESlateVisibility)`, `SetRenderOpacity`,
  `HorizontalBoxSlot:SetPadding/SetHorizontalAlignment/SetVerticalAlignment`,
  `KismetMaterialLibrary:CreateDynamicMaterialInstance(WorldContext, Parent, OptionalName, CreationFlags)`,
  `KismetRenderingLibrary:ImportFileAsTexture2D(WorldContext, Filename)`, `WidgetBlueprintLibrary:Create(World, Class, PC)`.
  Fonty: `/Game/UI/Fonts/Poppins-Regular_Font`, `Poppins-Medium_Font`, `Amiri-Regular_Font`.

### Powiadomienia
- `ADominionPlayerController:Client_DisplayTextNotification(FGameplayTag Tag, FText Text)`, `Client_DisplayFixedTextNotification(Tag)`;
  `UNotificationsSubsystem` (LocalPlayerSubsystem): `DispatchTextNotification(Tag, Text)`, `DispatchUpkeepNotification(EUpkeepRadialType,
  Current, Max, Blocked, FixedTextTag)`. Tagi GameplayTag nieznane (lista tagow w paku) - mod probuje tagiem z configu i ma wlasny
  pasek komunikatu w HUD jako pewna sciezke.

### Siedzenie / odpoczynek (do toalety)
- `pawn.PlayerRestComponent` (`UPlayerRestComponent`): `CurrentRestingAreaActor` (AActor*), `CurrentRestingAreaComponent`
  (`URestingAreaComponent`), `IsResting()`, `IsSleeping`, `SetRestingArea(Actor)`, eventy `RestingStartedEvent`, `RestingEndEvent`.
  `URestingAreaComponent`: `Rest(Player)`, `StopResting(Player)`, `IsResting(Player)`, `CurrentRestingPlayer`, `RestingMontage`.
  `UBedComponent : URestingAreaComponent` (lozka). Stolek/krzeslo maja najpewniej `RestingAreaComponent` (interakcja "odpocznij").
  **Detekcja "siedzi na toalecie" = `CurrentRestingAreaActor` valid + `BuildingPieceData` tego aktora.**
- `ABaseBuildingActor`: `BuildingPieceData` (UBuildingPieceData*), `DisplayName`, `SpudGuid` (FGuid - trwale ID sztuki ->
  tryb awaryjny "oznacz stolek jako toalete"), `InteractionComponent`, `BuildingPieceID`, `OnInteract(Player)`.
  Klasy BP: `BP_BaseBuilding_BaseActor_C` -> `BP_BaseBuilding_PropBase_C` (`FurnitureBonus`, `Cosiness Bonus`).
- Celowany obiekt: `pawn.InteractableDetector` (`UInteractableDetectorComponent`): `CurrentInteractable` (UInteractionComponent*),
  `CurrentWorldActor` (AActor*). `pawn.InteractionManager:Server_RequestInteraction(Collider, bSecondary, bRelease)`.
- `UBuildingPieceData`: `DisplayName`, `Description`, `Category` (FGameplayTag), `DisplayIcon`, `BuildableActor` (TSoftClassPtr<ABaseBuildingActor>),
  `Requirements[] {Amount, ItemData}`, `ConstructionXPOnBuild`, `PieceTag`, `BuildingPieceDataIndex`.
  Stolek: `/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Interior_Stool.BUILDPIECE_Interior_Stool`
  (obok: `_Chair`, `_Chair_Oak`, `_Armchair`, `_Table`, `_Shelf_Oak`, `_Bed`, `_BedRoll`).
- Stawianie budynku z kodu: `pc.BuildModeComponent` (`UBuildModeComponent`): `TrySpawnPieceAtLocation(const UBuildingPieceData*,
  FVector, FRotator)`, `Server_SpawnBuilding(PieceDataIndex, Transform, bGhost, SnappingMode, ...)` -> kandydat dla czaru Summon Privy.

### Czar Summon Shelter
- `USD_SummonShelter` (`UUtilitySpellData : UModularAbilityData`): `SpellDisplayName`, `CooldownDuration`, `SpellIcon`, `bNeedsUnlocking`,
  `CastType` (EUtilitySpellCastType), `PlacementActorClass` (TSoftClassPtr<AUtilitySpellPlacementVisualizer>), `SpellPlacementMontage`,
  `OwningPerk` (`PerkV2_Construction_SummonShelter`, `USkillPerkData.PerkUnlockInfo {AssociatedSkill, RequiredSkillLevel}`).
  Moduly (subobiekty): `SpellModule_Cast_0` (`UAbilityModule_Activate`), `SpellModule_CostItems_0` (`UAbilityModule_CostItems.ItemsCostInfo[]
  {ItemData, Count}`), `SpellModule_PlayMontage_0`, **`SpellModule_UtilityMagic_0` (`UAbilityModule_UtilityMagic.UtilitySpellClass`
  TSoftClassPtr<AUtilitySpell>) - to tu siedzi aktor czaru, ktory stawia namiot**. Wartosc sciezki: probe F9.
- `pawn.PlayerUtilityMagicComponent` (`UPlayerUtilityMagicComponent`): `SpellBeingPreparedOrCast`, `LastCastTimeBySpellData`,
  `OurSpellActors`, `Server_NotifyPreparingSpell(SpellData, CastId)` (hookowalne), `Client_NotifySpellOnCooldown`.
  `pc:GetSpellcastingComponent()` (`USpellcastingComponent`): `SelectedSpells`, `Server_SpawnSpellPlacementVisualizer(SpellData, CastID)`,
  `OnPlaceSpellInputActionTriggered()`. `AUtilitySpellPlacementVisualizer:GetTransformForSpell()`.
  `pawn.ProgressComponent`? -> `UProgressComponent`: `UnlockSpells(TArray<UUtilitySpellData*>)`, `IsSpellUnlocked(SpellData)`,
  `UnlockBuildings(...)`, `IsBuildingUnlocked(...)`, `SpellsUnlocked` (TSet).
- Runy potwierdzone: `/Game/Gameplay/Items/Resources/Magic/ITEM_Rune_<Air|Water|Earth|Fire|Law|Nature|Astral|Essence>`.

### Inne
- Emoty: `pawn.PlayerEmotesComponent:PlayEmote(int8 Index)`, `StopCurrentEmote()`, `EquippedEmotes[]`; dane `DA_Emote_{Yes,No,NoWay,Wave,Point,
  Celebrate}`; brak emoty siedzenia/kucania. Montaze kucania: `/Game/Art/Animation/PlayerM/Interact/AM_PlayerM_Interact_Wardstone_Crouch`.
- Materialy: `ITEM_Resources_Stone`, `ITEM_Resources_Plank_Ash`, `ITEM_Resources_Plank_Oak`, `ITEM_Resources_Wood_Ash` (`/Game/Gameplay/Items/Resources/...`).
- `pc.InventoryComponent`, `pc.InventoryController`, `pc.BuildModeComponent`, `pc.NotificationsRouter` (`UNotificationsRouter`).
- Wylaczono/usunieto: mod jednorazowy `NeedsModDump` (dumpy zrobione).

## RuneSchema 1.0.2 na buildzie 27268064 - wyniki testow na ekranie tytulowym (2026-12-13)

- Gra dostala hotfix 2026-12-12 ~11:00 (mtime exe), RuneSchema 1.0.2 wyszlo 2026-12-12 04:20 UTC - przed hotfixem.
- **Budynki (`buildings/*.jsonc`, `$Clone`) nie dzialaja**: loader tworzy klon (`created=1`), ale 0,6 s pozniej (InitGameState
  mapy menu) loguje `[BUILDING-ASSET][INVALID] owner='NeedsMod' key='Privy' clone lifetime was lost; registration refused`
  + `RS-BLD-016` i odmawia rejestracji wszystkich budynkow. Test z Lua (`FindAllOf("BuildingPieceData")` po 12 i 30 s):
  **0 obiektow `RuneSchemaBuilding_*`** - klon jest zbierany przez GC mimo `SetRootSet()` w loaderze
  (`source/raw/src/Loader/DragonWildsBuildingModLoader.cpp`, `CloneBuilding`/`GetValidBuilding`). To samo dla zrodla
  `BaseBuilding_New/.../Garou_Stool`, wiec nie zalezy od assetu. Prawdopodobnie UE4SS 4.0.0 + UE 5.6.1 (flaga RootSet).
  Nie ma issue na GitHubie (stan 2026-12-13). Plik `10-privy.jsonc` ma rozszerzenie `.disabled` do czasu naprawy.
- Czar (`spells/10-summon-privy.jsonc`, `NewSpells` + `Template` USD_SummonShelter): `created=1, errors=0` i obiekt
  `/Game/RuneSchema/NeedsMod/Spells/USD_SummonPrivy.USD_SummonPrivy` **istnieje** po 12 i 30 s na ekranie tytulowym
  (loader czarow nie ma problemu z GC). Czy pojawia sie w Spellbooku i czy `ReplaceModules: true` usuwa namiot - test w swiecie.
- Obejscie w modzie: czar "Przywolaj Wygodke" stawia zwykly stolek (`TrySpawnPieceAtLocation(BUILDPIECE_Interior_Stool)`) i
  oznacza go jako toalete po `SpudGuid` (`spell.lua: S.MarkSpawnedStool`); bez czaru: Insert oznacza dowolny mebel, F10 ulga obok. F11 odpada (gra przelacza nim tryb okienkowy), F10 wymaga wylaczenia
  ConsoleEnabler w mods.txt (robi to deploy.ps1), bo ten modul UE4SS otwieral nim konsole UE (migniecie okna + zamrozenie).

## Decyzje uzytkownika (2026-12-13)

- Serwer: dedykowany na 4netplayers, dostep FTP, konfiguracja automatyczna - uzytkownik nie moze podmieniac plikow.
  Wyszukiwanie (2026-12-13): 4netplayers reklamuje "mody i dodatki" dla Dragonwilds, ale nie ma ich instrukcji; inne hostingi
  (BisectHosting, Shockbyte) wymagaja UE4SS na serwerze I u graczy. Zalozenie robocze: **serwer bez modow**, wiec mod musi
  byc w pelni kliencki: licznik, HUD, komunikaty, oznaczanie mebli (SpudGuid), F10 - lokalne. Do sprawdzenia w multi:
  spowolnienie (serwer moze korygowac pozycje), czar RuneSchema (serwer nie zna USD_SummonPrivy - raczej nie zadziala),
  TrySpawnPieceAtLocation z klienta. Pytanie do supportu 4netplayers: czy jest wersja "UE4SS Support" / dostep do Binaries.
- Blad budynkow RuneSchema: czekamy (nie zglaszamy na razie).
- Nazwy: "Toaleta" i "Przywolaj Toalete" (zamiast Wygodka) - zmienione w kodzie, JSON i README.
- Plan awaryjny, gdy czar nie zadziala (np. na serwerze): namiot z vanilla Summon Shelter liczy sie jako toaleta -
  `config.lua: TOILET_SHELTER_COUNTS = true` (rozpoznanie po nazwie aktora: shelter/tent/namiot; nazwa aktora namiotu do
  potwierdzenia sonda F9 przy odpoczynku w namiocie - w dumpie jest tylko `BuildingShelter`/`CharacterShelterComponent`).
- Lagi: uzytkownik ma lokalny model muzyczny na GPU. W modzie dodany pomiar kosztu (`U.PerfReport`): linia w panelu F7 i
  wpis `[NeedsMod] perf: ...` w logu co 2 min (ms czasu gry na sekunde, max pojedynczego wywolania).
- Klawisze: F10 uzyj toalety (ConsoleEnablerMod : 0 w mods.txt, deploy.ps1 to ustawia), Insert oznacz; F11 = tryb okienkowy gry.

## Serwer dedykowany 4netplayers - rozpoznanie przez FTP, tylko odczyt (2026-12-13)

Dane dostepowe: `serwer ftp.txt` (nie commitowac). Dwa hosty na te same dane: serwer gry (IP, port 21) i `logs.4netplayers.de`
(archiwum logow: `/<id>/<RRRRMMDDGGMM>/console.log` + `RSDragonwilds.log`, nowy katalog przy kazdym restarcie).
- Build: Linux dedicated server, appid 4019830, buildid 27267061 (klient ma 27268064), ta sama wersja silnika
  `5.6.1-269512+++dominion+hotfix` co klient. Start: `-multihome=<ip> -Port=20500 -log -NewConsole`; drugi socket 8888.
  Ostatni restart 2026-12-13 06:20. Autozapis co 5 min do `RSDragonwilds/Saved/SaveGames/RimingWolrld.sav` (+ .backup).
- Struktura: `Engine/`, `RSDragonwilds/{Binaries/Linux, Content/Paks, Plugins/Developer/Sentry, Saved}`, `steamapps/`.
  **Brak** UE4SS (i tak nie ma go na Linuksa), brak `Content/Paks/~mods`, brak jakichkolwiek modow. Paki: tylko
  `RSDragonwilds-LinuxServer.{pak,ucas,utoc}` + `global.*`.
- Uprawnienia FTP: wszystkie katalogi i pliki naleza do konta FTP z prawem zapisu (`rwxrwxr-x`), wiec technicznie
  da sie wgrac pliki (np. `Content/Paks/~mods/*.pak`). Czy panel 4netplayers nie nadpisuje ich przy restarcie/aktualizacji -
  nieznane; uzytkownik twierdzi, ze konfiguracja jest automatyczna.
- `Saved/Config/LinuxServer/DedicatedServer.ini`: ServerName "4Netplayers RuneScape: Dragonwilds Server", swiat
  `RimingWolrld`, bez hasla swiata, PlatformPolicy=Crossplay, 2 znanych graczy z pelnymi uprawnieniami. `DedicatedServerReadme.md`
  (oficjalny): konfigurowalne tylko OwnerId, WorldPassword, AdminPassword, ServerName, DefaultWorldName. `Engine.ini` = standardowe
  sciezki pluginow (generowany).
- Log serwera: brak bledow zwiazanych z modami; zwykle bledy gry (goblin AI, ITEM_Cape_Community power level). Gracze lacza sie
  przez RedpointEOS (login `?Name=...`), rozlaczenie zapisuje stan postaci na serwerze (`PlayerStateSave`).
- Wniosek dla moda: serwer vanilla. Klient z UE4SS laczy sie normalnie (brak kontroli integralnosci po stronie serwera w logu).
  Wszystko, co dziala lokalnie (licznik, HUD, oznaczanie, F10), bedzie dzialac. Czar z RuneSchema i klon budynku - nie
  (serwer nie zna tych assetow). Ewentualny pak z modelem (Faza 4) mozna by wgrac do `~mods`, ale to tylko kosmetyka.

## Przycinki co 10 s + migajace okno + wysypka (2026-12-13, sesja 17:46-17:51) - ROZWIAZANE

- Przyczyna przycinek: `U.EnsureDir` robil `os.execute('if not exist ... mkdir ...')` przy kazdym zapisie stanu postaci
  (co 10 s, `State.SaveCharacter`). Uruchomienie cmd.exe z watku gry = migajace okno konsoli + zamrozenie na 5+ s
  (log gry: `UNetDriver::TickDispatch: Very long time between ticks. DeltaTime: 5.2` co ~10 s; licznik perf moda:
  `max 5447 ms (main.lua:34)`). Poprawka: zero `os.execute`/`io.popen` w modzie; katalog `Saved/` tworzy deploy.ps1,
  a gdy go nie ma, stan idzie do `<guid>.save.txt` obok skryptow (`state.lua: SavePaths/SavePathFor`).
- Wysypka 17:51: `GameThread timed out waiting for RenderThread after 120.00 seconds` -> watek renderowania (GPU) nie
  odpowiadal 2 min; gra sama sie zamknela (`RequestExit GameThreadWaitForTask`). To nie jest sciezka moda (Lua dziala na
  watku gry), najpewniej GPU zajete przez lokalny model muzyczny / sterownik. Nie wykluczone, ze zamrozenia z moda
  pogorszyly sytuacje. Po poprawce obserwowac, czy sie powtarza.
- Zasada na przyszlosc: zadnych polecen systemowych ani blokujacych I/O poza malymi plikami z watku gry.

## Sesja 19:18-19:29 na serwerze dedykowanym (2026-12-13, klient 27268064) - co dziala, co nie i dlaczego

Wszystkie dzisiejsze sesje gracza byly na serwerze 4netplayers (log gry: `NetMode = Client`, `Welcomed by server`),
nie w singleplayerze. Po poprawce `os.execute`: perf moda 5-10 ms/s (bylo ~180), gra plynna, zero bledow Lua.
- **Spowolnienie nie dzialalo**: klient serwera dedykowanego nie moze sam zmienic predkosci - serwer symuluje ruch
  po swojemu i koryguje pozycje. `MovementSpeedMultiplier` jest tez sterowany atrybutem
  (`MovemementSpeedMultiplierAttributeClass`). Nowy tryb `MOVEMENT_MODE = "input"` (movement.lua): skalujemy
  `MaxAcceleration` (= przyspieszenie wysylane w ruchu, serwer liczy z niego AnalogInputModifier, jak wychylenie galki)
  i rownolegle `MovementSpeedMultiplier` (zeby klient i serwer liczyli te sama predkosc). Re-apply co 0,1 s, baza =
  wartosc gry. Co 5 s w czasie spowolnienia log `movement: eff ... predkosc N cm/s` - **do sprawdzenia w logu po tescie**
  (jesli predkosc nie spada albo postac "guma", trzeba innego mechanizmu).
- **Kara odpoczynku nie dzialala**: `EnduranceComponent:AddEndurance` na kliencie: wywolanie ok, wartosc bez zmian
  (`74.56 -> 74.56`) - stat serwerowy (`OnRep_CurrentEndurance`). Teraz `E.AddEndurance` zwraca true tylko przy realnej
  zmianie; przy braku zmiany kara = zmeczenie na `AUTO_FATIGUE_SECONDS` (90 s) + `StaminaComponent:DecreaseStamina`.
- **Kara staminy "jak przy zmeczeniu"** (prosba uzytkownika): gra przy niskim odpoczynku naklada GE z
  `EnduranceComponent.EnduranceEffectLevels[].GameplayEffectsToApply[].Effect` (w dumpie: `GE_ModifyMaxStamina_C_0`,
  `GE_ModifyCarryWeightMax_Endurance_C_*` w `BP_EnduranceComponent`). Mod pozycza obiekt pasujacy do
  `FATIGUE_GE_SUBSTRINGS` i naklada go przez `UDominionGameplayEffectsComponent:InstantiateGameplayEffectFromSpec` +
  `ApplyGameplayEffect(pawn, pawn, handle, true)`, zdejmuje `RemoveGameplayEffect(handle)`. Log `fatigue: max stamina
  A -> B` pokaze, czy efekt dziala lokalnie na kliencie (**niezweryfikowane**; na serwerze dedykowanym moze byc tylko
  lokalny/wizualny). CTRL+6 wylacza.
- **Blokada sprintu/skoku** (pewne po stronie klienta, serwer tylko nie dostaje prosby o sprint):
  `USprintComponent:AddSprintInhibitor(obj)` / `UDominionMovementComponent:AddJumpInhibitor(obj)` z wlasnym obiektem-kluczem
  (`StaticConstructObject(/Script/CoreUObject.Object, pawn)`). Progi: 85 sprint, 95 skok.
- **Krzeslo**: brak wpisu w logu, bo mod loguje tylko przy wykrytej toalecie, a krzeslo nie bylo oznaczone (Insert).
  Teraz raz na kazde siadanie: `toilet: siedzi na [...] -> toaleta/nie toaleta` + podpowiedz w HUD przy liczniku >= 10.
- **RuneSchema zdejmuje nasze zamrozenie**: `PlayerControlFreezeGuard` wykryl `freeze_lock:BP_PlayerCharacter_C` i po ~3 s
  przywrocil sterowanie (log RS `[PLAYER-CONTROL][RESTORED]`). Blokada 4 s dziala wiec ~3 s. Akceptowalne.
- **Budowanie "nie dziala"** (zgloszenie uzytkownika): w logu klienta 8 wejsc w `DIM_BuildMode` (19:24-19:29) bez
  zadnego bledu ani komunikatu o postawieniu; log serwera (FTP, odczyt) tez milczy - `Server_SpawnBuilding(int32 index)` nie
  loguje odrzucen. Liczba `BuildingPieceData` klient = serwer = 1186, wiec indeksy sie zgadzaja. Mod nie dotyka budowania
  (hook tylko na `SpellcastingComponent:OnPlaceSpellInputActionTriggered`, czary). Nie da sie rozstrzygnac z logow -
  potrzebny test uzytkownika: (1) F6 (mod wylaczony) -> budowanie? (2) `mods.txt`: `NeedsMod : 0` -> ? (3) `RuneSchema : 0` -> ?
  oraz opis, co dokladnie sie dzieje (menu sie nie otwiera / duch czerwony / klik nic nie robi / komunikat gry).
- Uzupelnienie (objaw od uzytkownika): tryb budowania, duch zielony, klik = nic (jakby brak klikniecia). Stawianie
  w grze idzie przez `SpellcastingComponent.PlaceSpellInputAction` (UBuildModeComponent nie ma wlasnej akcji "postaw"),
  a mod mial hook na `OnPlaceSpellInputActionTriggered` (spell.lua). Hook wylaczony (`Config.SPELL_HOOK_ENABLED = false`),
  do potwierdzenia testem uzytkownika. Jesli to ono: czar trzeba wykrywac bez hooka (polling wizualizatora) - i tak
  na serwerze dedykowanym czar nie dziala. Krzeslo NIE ma byc toaleta (decyzja uzytkownika) - podpowiedz w HUD usunieta.

## Mod serwerowy (pak) - start realizacji PLAN-SERWER.md (2026-12-13, build 27268064)

- Srodowisko: Blender 5.3.1 jest; **brak Unreal Engine** i Epic Launchera; .NET 8/10 runtime bez SDK; brak narzedzi do pakow.
- Pobranie `retoc` (v0.1.5) zablokowane przez tryb auto (jak `repak`) - nie ponawiac z agenta; uzytkownik pobiera sam
  (instrukcja w odpowiedzi / README). `UAssetGUI` v1.1.0 (pojedynczy exe) - to samo.
- Z dumpu (Dominion.hpp), istotne dla paka:
  - `UBuildingPieceData`: `DisplayName`, `Description`, `Category` (tag), `DisplayIcon`, `BuildableActor` (soft class),
    `Requirements[]` (FResourceRequirement), `BuildingPieceDataIndex` (int32 **zapisany w assecie** - nowy budynek
    potrzebuje wolnego indeksu, 1186 przy obecnej liczbie 0..1185; replikacja `Server_SpawnBuilding(int32 index)` idzie
    po tym indeksie), `bIgnoreAutomaticUnlocks`, `bOnlyAvailableToHost`, `PlacementPlayerHooks`, `BuildingPieceValidationTests`.
  - Menu budowania: `FBuildableItemCollection { Label, Collection[] (soft UBuildingPieceData), bFavouritesCategory }` -
    lista kategorii jest jawna w jakims assecie (do znalezienia po rozpakowaniu: szukac "BuildableItemCollections").
    Nowy budynek trzeba dopisac do tej kolekcji (patch assetu), nie wystarczy dodac plik.
  - `UUtilitySpellData`: `SpellDisplayName`, `CooldownDuration`, `SpellIcon`, `bNeedsUnlocking`, `CastType`,
    `PlacementActorClass`, `SpellPlacementMontage`, `OwningPerk` (USkillPerkData). Moduly (AbilityModule_*) jako
    podobiekty: `SpellModule_UtilityMagic_0` stawia namiot - tam wskazanie aktora do podmiany na toalete.
  - `USkillPerkData`: `PerkName`, `PerkModules[]`, `PerkUnlockInfo` - czar w ksiedze = perk; `bNeedsUnlocking=false`
    moze wystarczyc (jak w RuneSchema), do potwierdzenia.
- Model (Faza S5.1 zrobiona na zapas): `model/make_toilet.py` (Blender headless) -> `model/SM_Toaleta.fbx`
  (232 tris, 3 materialy: Wood/Dark/Metal, UV smart project, origin na podlodze, metry -> UE cm),
  `model/preview_toaleta.png`, `model/toaleta.blend`. Skrzynia z deska z dziura, oparcie, wiadro. Bez UE nie da sie
  go upiec - czeka na decyzje o instalacji UE 5.6.

## Budowanie na serwerze dedykowanym: najpewniej blokuje RuneSchema (subagent, 2026-12-13, sesja 20:09)

- Hook NeedsMod odrzucony jako przyczyna: w sesji 20:09 log ma `spell: hook ... wylaczony`, brak `Registered native hook
  ... OnPlaceSpellInputActionTriggered`, a budowanie dalej nie dziala (1 wejscie w DIM_BuildMode bez efektu).
- Mechanizm "postaw": brak osobnej akcji IA_Building_Place; potwierdzenie przez wspolna akcje czaru/akcji glownej,
  finalnie RPC `UBuildModeComponent::Server_SpawnBuilding(int32 index, FTransform, ...)`. Odrzucenie przez serwer
  wracaloby jako `UBuildInteractionComponent::Client_ShowValidityNotification` - brak komunikatu = RPC nie wychodzi.
- `Mods/RuneSchema/dlls/main.dll` zawiera literal `/Script/Dominion.BuildModeComponent:Server_SpawnBuilding` (prehook)
  i komunikat **RS-NET-003** "Building placement identity not verified ... The individual placement is blocked before
  native spawning ... enable the current RuneSchema networking plugin on both sides". Serwer nie ma RuneSchema
  (`[HELPY][MARKS][SYNC][WAITING] Owned player mark bridge is unavailable`), wiec weryfikacja nigdy sie nie konczy.
  RS-NET-003 nie jest logowany przy `advancedLogging=false` - hipoteza, nie twardy dowod.
- Odrzucone: HUD moda (SelfHitTestInvisible), Keybinds/CheatManager/BPModLoader UE4SS, ImGui (wylaczone), Helpy.exe
  (nakladka nieaktywna), indeksy BuildingPieceData (1186=1186).
- Test rozstrzygajacy: `ue4ss/Mods/mods.txt` -> `RuneSchema : 0`, restart, budowanie na serwerze. NeedsMod dziala bez
  RuneSchema (traci tylko czar z JSON, ktory na serwerze i tak nie dziala). Alternatywa z dowodem: w
  `Mods/RuneSchema/settings/settings.ini` `advancedLogging = true` i `[bridgeDiagnostics] verbose = true`, szukac RS-NET-003.
- Wniosek dla PLAN-SERWER: na serwerze dedykowanym klient NIE powinien miec RuneSchema (pak z assetami go zastepuje).

## Faza S0 wykonana (2026-12-13 wieczor, build klienta 27268064)

- Narzedzia: `tools/retoc/retoc.exe` 0.1.5 (uzytkownik pobral; dziala), UAssetGUI - uzytkownik pobral **zrodla** zamiast
  `UAssetGUI.exe` (potrzebny plik `UAssetGUI.exe` z release v1.1.0). Bez niego edycje robimy bajtowo (tylko napisy tej samej dlugosci).
- Pak klienta: IoStore **niezaszyfrowany**, flaga Indexed, 134918 chunkow / 81514 pakietow, ale `retoc list` nie daje
  sciezek; `retoc to-legacy -f <nazwa>` rozwiazuje sciezki z naglowkow pakietow i wyciaga pojedyncze assety w <1 s.
  Legacy `RSDragonwilds-Windows.pak` (316 MB): v11, bez szyfrowania i kompresji; zawiera `RSDragonwilds/Config/*.ini`,
  `RSDragonwilds/AssetRegistry.bin` (31,9 MB) i `Content/Localization`. Czytnik: scratchpad `pakindex.py` / `pakget.py`
  (wyciagniete do `work/pak/`).
- Wyciagniete do `work/legacy/`: `BUILDPIECE_Interior_Stool` (+DerivedData), `BP_BaseBuilding_Chair_Stool`,
  `USD_SummonShelter`, `DA_BuildPieceCatalogue_Default`.
- **Rejestracja budynkow** = AssetManager: `DefaultGame.ini` `+PrimaryAssetTypesToScan=(PrimaryAssetType="BuildingPieceData",
  AssetBaseClass="/Script/Dominion.BuildingPieceData", Directories=((Path="/Game/Gameplay")))` -> w cooked buildzie skan idzie
  po **AssetRegistry.bin** (wpis: asset_class BuildingPieceData, tagi InternalName/NativeClass/PersistenceID/
  PrimaryAssetName/PrimaryAssetType). `DefaultBuildingSettings.ini`: `BuildingPieceArray` pusty (lista powstaje w runtime),
  `BuildPieceCatalogueRef=/Game/Gameplay/BaseBuilding_New/BuildingPieces/DA_BuildPieceCatalogue_Default` (strony menu).
- **Rejestracja czarow** = `[/Script/Dominion.UtilitySpellDataSubsystem] +DataPaths=/Game/Gameplay/UtilityMagic` (+ sciezki
  pluginow DLC) - tez przez AssetRegistry.
- Wniosek: nowy asset wymaga wpisu w AssetRegistry.bin. Jedyny AssetRegistry.bin laduje sie z `RSDragonwilds/AssetRegistry.bin`
  (pak o najwyzszym priorytecie wygrywa), wiec mod musi dostarczyc **caly scalony rejestr** (oryginal + nowe wpisy, 32 MB).
  retoc ma w bibliotece pelny serializer (`AssetRegistry::add_asset/serialize`), ale CLI tylko czyta; brak Rusta u uzytkownika.
  Do zrobienia: port czytnika/zapisu rejestru do Pythona (wzor: `retoc/src/asset_registry.rs`, kopia w scratchpadzie) albo
  prosba o `cargo` i mala binarka na bazie retoc.
- Stool: `BuildableActor=/Game/Gameplay/BaseBuilding/Actors/Props/Cosiness/BP_BaseBuilding_Chair_Stool`, ikona
  `T_Icon_Stool_01v1`, tag `BaseBuilding.PieceType.Prop`, koszt `ITEM_Resources_Plank_Ash`, XP `DT_XPEvents_Building`,
  DisplayName "Stool", opis "A simple stool.", PersistenceID `K7mX0k77vf-bDuWD2bEx6Q` (nowy asset = nowe ID).
- Summon Shelter: `BP_Magic_SummonShelter` (aktor czaru, stawia namiot), `BP_SpellPlacementVisualizer_SummonShelter`,
  montaz `AM_PlayerM_Sorcery_Spellcast_SummonShelter`, runy Earth+Astral, ikony Construction; perk w `PerkUnlockInfo`.

## Faza S1.1 - pak testowy wgrany (2026-12-13)

- `work/mod_test/`: kopia stolka z `DisplayName` "Stool" -> "TEST!" (patch bajtowy, ta sama dlugosc).
  `retoc to-zen --version UE5_6` -> `work/out/zzz_NeedsModTest_P.{utoc,ucas,pak}` -> skopiowane do
  `RSDragonwilds/Content/Paks/~mods/`. **Test uzytkownika**: swiat lokalny, menu budowania, kategoria komfort: stolek ma
  nazywac sie "TEST!". Jesli nie - sprawdzic w logu gry `LogPakFile`/`LogIoStore` czy pak zamontowany.

## Wynik testu S1.2 i budowa toalety (2026-12-13 ~21:00, klient 27268064, serwer build z 2026-12-09)

- Test uzytkownika (swiat lokalny): stolek nazywa sie "TEST!" -> paki z `~mods` sa montowane i nadpisuja assety gry.
  Budowanie dziala po `RuneSchema : 0` (potwierdza winowajce RS-NET-003). Czar "Przywolaj toalete" zniknal (dodawalo go
  RuneSchema) - zgodnie z planem zastapi go czar z paka (S2.3).
- Wlasne narzedzia (Python, bez zaleznosci), bo UAssetGUI.exe nadal brak, a retoc nie zapisuje rejestru:
  - `tools/cityhash64.py` - CityHash64 (hash FName w FNameBatch); `tools/assetregistry.py` - odczyt/zapis AssetRegistry.bin
    (FixedTags, v21) **bajt w bajt identyczny** z oryginalem klienta i serwera, wszystkie hashe nazw zgodne; `--clone` dopisuje
    kopie wpisu. Ogon pliku (zaleznosci) = 16 B, kopiowany bez zmian.
  - `tools/legacy_asset.py` - summary/nazwy/importy/eksporty cooked .uasset 5.6 (unversioned); `rename`, `set_name`,
    `insert_export_names` (nazwy dla danych eksportu musza byc w pierwszych `names_from_export_count` - retoc kopiuje do zen
    tylko te), `replace_export_bytes` (poprawia SerialSize/Offset/BulkDataStart).
  - `tools/pakwrite.py` - legacy .pak v11 bez kompresji; hash sciezek FNV64 w wariancie UE (stale zamienione, lowercase,
    UTF-16LE) zweryfikowany: 4780/4780 wpisow paka gry. Lokalny naglowek wpisu ma Offset=0 (jak UnrealPak).
  - `tools/build_server_mod.py` - caly pipeline: klon stolka -> `/Game/Gameplay/NeedsMod/BUILDPIECE_Toaleta`
    (DisplayName "Toaleta", opis PL bez ogonkow, nowe klucze FText - brak tlumaczenia = tekst zrodlowy; PersistenceID
    `NeedsModToaleta0000001`, InternalName `buildpiece_toaleta`), wpis do `CollectionTableChair` w `DA_BuildPieceCatalogue_Default`
    (za stolkiem; count 14->15), scalone rejestry: klienta (`work/mod_build_pak`) i serwera (`work/mod_build_pak_server`).
- Odkryte uklady danych (uexp stolka): naglowek unversioned 7 fragmentow + 1 B maski zer; soft object ptr = FName+FName+FString
  (20 B, lista soft paths w summary pusta); FText = flags u32 + typ i8 (0) + namespace FString + key FString + source FString;
  struktury bez natywnej serializacji (FGameplayTag, FDataTableRowHandle, FResourceRequirement) maja wlasny naglowek
  unversioned (2 B). `BuildingPieceDataIndex` NIE jest zapisany w assecie (=0) - indeks nadaje gra w runtime ze skanu
  AssetManager, wiec klient i serwer musza miec identyczny zestaw BuildingPieceData (ten sam pak na obu!).
  DerivedData stolka (mesh SM_Stool_01v1, dzwieki, profil stawiania) wspoldzielone - nie ma wstecznej referencji do piece data.
- Rozpoznanie w Lua: `toilet.lua` sprawdza DisplayName/pelna nazwe `BuildingPieceData` siedziska wobec `TOILET_NAME_SUBSTRINGS`
  ("toaleta") - klon bedzie rozpoznany bez zmian w modzie.
- Paki: `retoc to-zen` -> `zzz_NeedsMod_P.utoc/.ucas` (+ pusty stub .pak, 0 plikow); rejestr w osobnym
  `zzz_NeedsModRegistry_P.pak` (31 MB). Konwersja zwrotna (`to-legacy` z global.utoc gry) potwierdza nazwy/klucze/wpis katalogu.
  Zainstalowane w `Content/Paks/~mods/` klienta (gra byla wlaczona - pak testowy `zzz_NeedsModTest_P.*` zablokowany, do usuniecia).
- Serwer (FTP, tylko odczyt): `RSDragonwilds/Content/Paks/` = `RSDragonwilds-LinuxServer.pak` (299 MB, v11, bez szyfrowania,
  4756 plikow), `.utoc` 10 MB, `.ucas` 4,4 GB, `global.*`; **brak `~mods`**. Rejestr serwera pobrany zakresowo
  (`scratchpad/ftp_pakfile.py`, curl -r) -> `work/server_pak/RSDragonwilds/AssetRegistry.bin` (31,4 MB, ta sama wersja 21;
  89632 wpisy vs 89606 klient - roznice to czcionki (klient) i dzwieki (serwer); stolek, katalog, USD_SummonShelter sa na serwerze).
  Pak serwera gotowy: `work/out_server/` (utoc/ucas/pak + rejestr serwera). Upload czeka na zgode (S3.1).

## Test toalety nr 1 (2026-12-13 21:10) - brak w menu; przyczyna i poprawka

- Log gry (`%LOCALAPPDATA%\RSDragonwilds\Saved\Logs\RSDragonwilds.log`): osobny `zzz_NeedsModRegistry_P.pak` -> "Mounting pak file",
  potem tylko `Warning: IoStore container ..._P.utoc not found` i **brak "Mounted Pak file"** -> pak bez pary .utoc nie montuje sie
  w tej grze. Kontener `zzz_NeedsMod_P.utoc` montuje sie (Order=103, NumPackages=2). Efekt: stary rejestr, `BuildingPieceData
  data assets loaded: 1186` (ma byc 1187).
- Poprawka: AssetRegistry.bin wkladamy do paka towarzyszacego kontenerowi (`zzz_NeedsMod_P.pak` zamiast pustego stubu retoc).
  Zasada: **kazdy .pak w ~mods musi miec .utoc/.ucas o tej samej nazwie**. Zainstalowane 21:16 (gra byla wlaczona -> test
  wymaga restartu gry). Kontrola po tescie: w logu `data assets loaded: 1187` i linia `Mounted Pak file '...zzz_NeedsMod_P.pak'`.

## Test toalety nr 2 (2026-12-13 21:20) - pak zamontowany, nadal 1186; przyczyna nr 2

- Log: `Mounted Pak file '...zzz_NeedsMod_P.pak'` + kontener OK, `Premade AssetRegistry loaded`, ale `BuildingPieceData data
  assets loaded: 1186`. Budynki laduje `[/Script/Dominion.BuildingPieceSubsystem]` z `DefaultGame.ini`:
  `+DataPaths=/Game/Gameplay/BaseBuilding/Data/BuildingPieces`, `/Game/Gameplay/BaseBuilding_New` (+ pluginy DLC) - nasz
  `/Game/Gameplay/NeedsMod/` lezal poza tymi sciezkami. Kazdy subsystem danych (Item, Recipe, UtilitySpellData, SkillPerk...)
  ma wlasna liste `DataPaths` - nowe assety musza lezec w jednej z nich.
- Poprawka: toaleta pod `/Game/Gameplay/BaseBuilding/Data/BuildingPieces/Furniture/Comfort/BUILDPIECE_Toaleta` (obok stolka).
  Przebudowane i zainstalowane 21:47 przy zamknietej grze. Kontrola: `data assets loaded: 1187`.

## Test toalety nr 3 (2026-12-13 22:17) - 1187 zaladowanych, nadal brak w menu -> odblokowania

- Log: `BuildingPieceData data assets loaded: 1187` -> rejestr z naszego paka dziala, toaleta jest zarejestrowana.
- Menu budowania pokazuje tylko budynki odblokowane (`UProgressComponent.BuildingsUnlocked`, `IsBuildingUnlocked`).
  Stolek odblokowuje perk `PerkV2_Construction_CreatureComforts` (modul `SkillPerkModule_BuildingPieces.BuildingPiecesToUnlock`,
  16 pozycji). Inne zrodla: `FProgressionBundleRow.UnlockedBuildings` (DT_Progression_*), `FAgilityCourseReward`.
- Poprawka: toaleta dopisana za stolkiem do listy tego perka (eksport 2, nazwy wstawione przed `names_from_export_count`).
  Pak przebudowany i zainstalowany 22:19 (gra zamknieta). Jesli gracz ma perk juz kupiony, odblokowanie moze wymagac
  ponownej aktywacji modulu przy wczytaniu - do sprawdzenia.
- Lua: nowy `diag.lua` (CTRL+7): FindAllOf BuildingPieceData, szuka "Toaleta", sprawdza `BuildingsUnlocked` w
  `ADominionPlayerController.ProgressComponent` i awaryjnie wola `UnlockBuildings({toaleta})` (w swiecie solo gracz jest
  hostem, wiec to autorytatywne). Wdrozone deploy.ps1 22:20.

## Czar "Przywolaj toalete" v1 (2026-12-13 22:35)

- Test nr 4: toaleta (budynek) widoczna i dziala po dopisaniu do perka Creature Comforts.
- `BP_Magic_SummonShelter` to samodzielny aktor (namiot: mesh SM_Summon_Tent_01, BedComponent, RestingArea, Niagara, czas
  zycia z AUtilitySpell Starting/Effect/EndingDuration), NIE stawia budynku. Czar v1 = klon danych `USD_Toaleta` + klon aktora
  `BP_Magic_Toaleta` (pod `/Game/Gameplay/UtilityMagic/PerkSpells/NeedsMod/`, w DataPaths UtilitySpellDataSubsystem) z tym samym
  wygladem namiotu; mod rozpoznaje go po nazwie klasy ("toaleta" w FullName aktora odpoczynku). Koszt run 10+10 -> 5+5
  (SpellModule_CostItems), nazwa "Przywolaj toalete", nowy klucz FText, PersistenceID `NeedsModSpellToaleta01`.
  Rejestr: wpisy USD + Blueprint + BlueprintGeneratedClass (GeneratedClass, BlueprintPath, ModuleName, ImplementedInterfaces,
  ActorMetaData = base64 z FStringami sciezki/klasy - podmienione z poprawka dlugosci).
- Klonowanie Blueprintu: zamiana podciagu w mapie nazw + nazwa pakietu (bytecode i eksporty odwoluja sie indeksami) - 371 nazw.
- Odblokowanie czaru: `bNeedsUnlocking` nie jest zapisany w assecie (domyslna z CDO), perk SummonShelter ma modul
  `SkillPerkModule_Spell` z JEDNYM `SpellData` (drugi modul = nowy eksport, odlozone). v1: CTRL+7 wola `UnlockSpells`
  (host solo) i loguje CDO bNeedsUnlocking. Na serwerze dedykowanym odblokowanie jest po stronie serwera - do rozwiazania.
- Pak z 5 pakietami zbudowany 22:35 (work/out, work/out_server); instalacja czeka na zamkniecie gry (utoc/ucas zablokowane).
- Test czaru nr 1 (22:48): crash przy starcie, `ObjectSerializationError ... SpellModule_Cast_0: Serial size mismatch:
  Expected read size 27, Actual read size 30`. Przyczyna: `replace_fstring` zawsze poprawialo SerialSize eksportu 0 (modul
  Cast, oryginalnie 30 B), a podmieniane FStringi leza w eksporcie 5 (USD: nazwa +3 B, InternalName -6 B -> 263 -> 260 B).
  Naprawa: eksport wybierany po offsecie w .uexp + asercja rozmiarow [30,57,26,37]. Przebudowane i zainstalowane 22:52.

## Test czaru nr 2 (2026-12-14 12:41-12:53) - czar dziala, "brak ulgi" = licznik ponizej progu

- Start bez crasha; log: `UtilitySpellData data assets loaded: 47` (bylo 46), `BuildingPieceData ... 1187`. CTRL+7: czar znaleziony,
  `bNeedsUnlocking=true`, `UnlockSpells -> true` -> czar w ksiedze. Rzucony namiot `BP_Magic_Toaleta_C` jest rozpoznany jako
  toaleta (`toilet: siedzi na [ | BP_Magic_Toaleta_C ...] -> toaleta`), ale ulgi nie bylo, bo chwile wczesniej gracz zrobil
  ulge na stolku (licznik 0) i `TOILET_MIN_METER = 10` blokowal. Nie blad paka. Dodano komunikat "Nie musze jeszcze." + wpis
  `toilet: licznik X < 10` raz na siadanie (toilet.lua), deploy 12:58. Test: CTRL+F9 (+15), usiasc w namiocie-toalecie.
- RuneSchema bylo aktywne mimo `RuneSchema : 0` w mods.txt - UE4SS wlacza mod przez `Mods/RuneSchema/enabled.txt`. Plik
  przemianowany na `enabled.txt.disabled` (zgoda uzytkownika), skutek po restarcie gry. Bez RuneSchema: brak HUD-loadera
  RuneSchema (NeedsMod rysuje pierscien sam), budowanie na serwerze odblokowane.
- Model toalety: w grze nie ma siatki wychodka/latryny (przeszukany rejestr: 5551 SM_*). Bez UE: podmiana importu siatki w
  BP_Magic_Toaleta / aktorze stolka na istniejaca (kandydaci: SM_Bucket_01, SM_WaterBarrel_01, SM_Garou_Barrel_Open,
  SM_Village_Trough_v1, SM_Stool_01v1). Wlasny model = Faza S5 (UE 5.6 + cook Windows i LinuxServer).

## Beczka jako toaleta (2026-12-14 13:00-13:30) - pak v3 zbudowany i zainstalowany u klienta, NIEPRZETESTOWANY

- Decyzja uzytkownika: model toalety = otwarta beczka `SM_Garou_Barrel_Open` (`/DowdunReach/Art/Env/Props/Env_Props/Interior/`,
  plugin DowdunReach jest w rejestrze klienta i serwera, 4937 assetow; 139x164x169 cm, 1 material). Skala `BARREL_SCALE = 0.38`
  (~53x62x64 cm; stolek 42x41x51). Ulga w namiocie dzialala (test uzytkownika) - po CTRL+F9.
- Nowe narzedzie `tools/usmap.py`: parser .usmap (format UE4SS v4: dlugosc nazwy u16, enumy z wartoscia i64) + `parse_fragments`
  naglowka unversioned. **Indeksy wlasciwosci unversioned ida od klasy pochodnej do bazowej** (StaticMeshComponent: [4] StaticMesh,
  [43] OverrideMaterials, [141] BodyInstance, [158] AttachParent, [162] RelativeLocation, [163] RelativeRotation,
  [164] RelativeScale3D (3x double), [170] bVisible, [176] bHiddenInGame). Fragment u16: skip = bity 0-6, hasZero = bit 7,
  last = bit 8, liczba wartosci = bity 9-15. Ogon eksportu StaticMeshComponent po wlasciwosciach = 20 B (`00*12 01 00 00 00 00*4`).
- `build_server_mod.py` (v3, `--pack` robi retoc to-zen + pakwrite do work/out i work/out_server):
  - `BP_BaseBuilding_Toaleta` = klon aktora stolka (`BP_BaseBuilding_Chair_Stool`), import siatki -> beczka, eksport `Mesh`:
    dopisany fragment [164] RelativeScale3D = 0.38 (42 -> 68 B). `BUILDPIECE_Toaleta` wskazuje go (soft ref, nazwy 1 i 4).
  - `BUILDPIECE_Toaleta_DerivedData` = klon DerivedData stolka z siatka beczki; ISM **bez skali** (RelativeScale3D trzeba by
    wstawic za BodyInstance o nieznanej dlugosci - wymaga parsera wlasciwosci). Jesli duch stawiania / postawiony mebel bedzie
    wielki (pelna beczka), to ISM z DerivedData renderuje i trzeba to dorobic.
  - `BP_Magic_Toaleta`: siatka namiotu -> beczka w StaticMeshTentBody (OverrideMaterials [M_SummonShelter_Tent] -> [null],
    skala 0.38) i StaticMeshCollisionOnly (dopisana skala 0.38); Bedroll StaticMesh -> null; InteractionCollider przeniesiony
    z wejscia namiotu (0, 94.7, 73) na (0, 0, 30), skala 0.7. GrassMask i Niagara bez zmian. Spanie w beczce zostaje (BedComponent).
  - Rejestr: + Blueprint/BlueprintGeneratedClass `BP_BaseBuilding_Toaleta` (ActorMetaData z podmiana FString), + DerivedData.
    Klient 89613 wpisow, serwer 89639. Kontener: 7 pakietow (utoc 1651 B, ucas 305 KB), pak z rejestrem 31,9 MB.
- Kontrola: `retoc to-legacy` (global.utoc + nasz utoc w scratchpadzie) odtwarza 7 assetow, skale/polozenia zgadzaja sie;
  importy spoza kontenera pokazuje jako UnknownPackage (ograniczenie narzedzia). Identyfikator pakietu beczki (CityHash64 z
  lowercase UTF-16, w utoc zapisany big-endian) jest w `dumps/utoc_list.txt` (kontener gry) i 3x w naszym ucas; stolek/namiot 0x.
- Zainstalowane 13:18 w `~mods` (gra byla zamknieta). Test: menu budowania -> Toaleta = mala beczka; usiasc; czar -> beczka
  zamiast namiotu, ulga po siadaniu; sprawdzic rozmiar ducha stawiania. Log: `BuildingPieceData ... 1187`, brak `Serial size`.

## Beczka - testy 13:41-14:00 (2026-12-14): wynik, crash diagnostyki, podwojna skala w aktorze czaru

- Test 13:41: budynek Toaleta nie byl w tej sesji stawiany; "mala beczka" = beczka z czaru. Duch celowania byl namiotem
  (`BP_SpellPlacementVisualizer_SummonShelter` z USD) -> sklonowany jako `BP_SpellPlacementVisualizer_Toaleta` (StructureBody:
  siatka beczki, dopisana [164] RelativeScale3D 0.38; 68 -> 92 B), USD_Toaleta przepiety, rejestr +2 wpisy. Potwierdzone 13:53.
- CTRL+7 (diag.lua) 13:51 wywolal crash gry: `K2_GetComponentScale`/`IsVisible` na KAZDYM StaticMeshComponent z `FindAllOf`
  (takze szablony/CDO bez swiata). Zasada: funkcje silnika tylko na obiektach, ktorych FullName zawiera `PersistentLevel`
  (lancuch outerow `.../Level/World`); odczyt wlasciwosci jest bezpieczny. `EnableHotReloadSystem = 1` w UE4SS-settings.ini
  (CTRL+R przeladowuje mody Lua bez restartu gry; pak nadal wymaga restartu).
- Zrzut 13:58 (skale swiata): budynek `BP_BaseBuilding_Toaleta_C.Mesh` world 0.38 = OK (uzytkownik: wyglada dobrze).
  Czar: `StaticMeshCollisionOnly` world 0.38, `StaticMeshTentBody` rel 0.38 ale **world 0.14** -> korpus jest dzieckiem
  komponentu kolizji, skale sie mnoza. GrassMask world 57x65x14 (dziecko korpusu). InteractionCollider world 0.17 (rodzic ~0.24-0.38).
  Poprawka (pak v5, 14:02): korpus rel 1.0 (dziedziczy 0.38), kolizja 0.38, InteractionCollider rel (0,0,60) skala 1.2.
  Krzywa `CF_SummonShelterSize` (0.4 -> 1.0, SetRelativeScale3D w BP) nie nadpisala skal w zrzucie - cel krzywej nieznany.
- Duchy budynku: FindAllOf zwraca 2 dodatkowe `BP_BaseBuilding_Toaleta_C` w PersistentLevel ze skala 0 w (0,0,0) - podglad, normalne.
- Pak v5 zbudowany (work/out, work/out_server), instalacja czeka na zamkniecie gry.

## Pak v5 OK, v6 = siedzenie na beczce z czaru (2026-12-14 14:10-14:25)

- v5 (skala tylko na rodzicu) potwierdzony przez uzytkownika 14:20: beczka z czaru ma dobry rozmiar. Problem: postac sie na niej
  KLADZIE (BedComponent `Bed`: RestingMontage `AM_PlayerM_Bed_Sleep`, RestLoopSectionName `SleepLoop`, kamera
  `SummonShelterRestingModeCameraProfile`, PlayerRestingTransformSettings height 105 / forward 15 / yaw 0).
  Siedzisko (`BP_BaseBuilding_Seat`, RestingArea_GEN_VARIABLE): montaz `AM_PlayerM_Interact_ChairIdle`, sekcja `Default`,
  height 88, forward 0, bez profilu kamery.
- v6: w `Bed_GEN_VARIABLE` (eksport 1, 77 B, naglowek `82 02 02 0d 01`, maska zer `01` -> bRequiresClaimingToSleepIn=false):
  import montazu przemianowany na ChairIdle, sekcja -> `Default` (nazwa dopisana przez insert_export_names), kamera -> null,
  height 88, forward 0. Spanie/przeskok nocy (TrySleepOrRest w BP) zostaje - do obserwacji. Pak w work/out + out_server,
  **czeka na zamkniecie gry** (instalacja). Jesli postac siedzi za nisko/wysoko: zmienic height (88) w build_spell_actor.
- Nowe zyczenia uzytkownika zapisane w PLAN-SERWER.md (Z1-Z4): ulga tylko na toalecie (wylaczyc CTRL+F8), ulga 10/s (~10 s),
  lokalny serwer dedykowany do testow przed 4netplayers (SteamCMD app 4019830; Jagex: Windows i Linux 64-bit, start wymaga
  Owner ID gracza; rejestr serwera Windows = trzeci wariant build_registry z paka RSDragonwilds-WindowsServer).

## Lokalny serwer dedykowany (2026-12-14 14:30-14:40) - dziala, pak zamontowany

- SteamCMD pobrany bez blokady (`tools/steamcmd/`, steamcdn-a.akamaihd.net). Pierwszy start tylko aktualizuje steamcmd (exit 7),
  drugi instaluje: `steamcmd +force_install_dir D:\DragonwildsServer +login anonymous +app_update 4019830 validate +quit`
  (4,6 GB, buildid 27267061; klient 27268064 - inne appid, wersja gry zgodna, zob. "Mounted" i 1187 nizej).
- Uklad: `D:\DragonwildsServer\RSDragonwildsServer.exe` (-log -NewConsole), paki `RSDragonwilds\Content\Paks\RSDragonwilds-WindowsServer.*`
  (+ global.*), config `RSDragonwilds\Saved\Config\WindowsServer\DedicatedServer.ini` (sekcja `[/Script/Dominion.DedicatedServerSettings]`:
  ServerGuid, OwnerId, ServerName, DefaultWorldName, WorldPassword, PlatformPolicy=Crossplay; serwer przepisuje plik przy starcie,
  klucz AdminPassword usunal), zapisy `RSDragonwilds\Saved\SaveGames`, log `RSDragonwilds\Saved\Logs\RSDragonwilds.log`.
  Porty: gra 7777 UDP, beacon 8888. Skrypty: `tools/local_server/{DedicatedServer.ini,install_mod.ps1,start.ps1}`.
- `tools/pakread.py` (nowy): wyciaga plik z legacy .pak v11 (wpis bez kompresji; indeks katalogow + zakodowane wpisy, lokalny
  naglowek 53 B). Sprawdzony: AssetRegistry.bin klienta bajt w bajt. Rejestr serwera Windows -> `work/server_win_pak/`
  (31,6 MB, 89608 wpisow po scaleniu; klient 89615, Linux 89641). build_server_mod.py: trzeci wariant `work/out_server_win`.
- Start serwera z pakiem v6 w `~mods`: `Mounted IoStore container ... zzz_NeedsMod_P.utoc` (EntryCount=9) + `Mounted Pak file`,
  `[DedicatedServer] BuildingPieceData data assets loaded: 1187`, swiat `NeedsModTest` (slot zapisany), OwnerId z ini
  przyjety (LogNetSessionSettings ["OwnerId"]), nasluch 0.0.0.0:7777 (GameNetDriver) i 8888 (beacon), EOS login OK.
  Test klienta: Direct IP 127.0.0.1:7777 albo swiat publiczny "NeedsModTest". Serwer uruchomiony 14:37 (procesy w tle).

## Z2+Z3 w Lua (2026-12-14 14:55) + wynik testu serwera lokalnego

- Test uzytkownika na lokalnym serwerze (klient 127.0.0.1:7777): budynek Toaleta i czar dzialaja. Czar byl juz odblokowany
  na postaci (UnlockSpells z sesji solo zapisany w postaci?) - hipoteza, nie dowod; odblokowanie na serwerze nadal otwarte.
- Z3: `relief.lua` - ulga "toilet" to petla U.Every co RELIEF_TICK_SECONDS (0.5 s), licznik -= 10/s (Meter.Add(-x, false)
  przez Relief.OnDrain), koniec przy 0 (+5 odpoczynku, komunikat, cooldown, Reset). `opts.stillValid()` z toilet.lua:
  siedzenie na TYM samym aktorze (FullName) / F10: odleglosc <= TOILET_USE_RANGE_CM; false = "Przerwane.", reszta zostaje.
  Auto-ulga przy 100 (kara) nadal natychmiastowa. Z2: CTRL+F8 tylko przy `Config.DEBUG_KEYS = true` (domyslnie false),
  inaczej komunikat "Ulga tylko na toalecie."; CTRL+F9 (+15) zostaje do testow. Deploy 14:55; w grze CTRL+R (hot reload) albo restart.

## Refaktor Lua 0.2.0 (2026-12-14 15:10): bez RuneSchema, bez spell.lua

- Test uzytkownika: Z2+Z3 "dziala idealnie" na lokalnym serwerze. Czar na serwerze bez priorytetu (budynek tani).
- Usuniete: `NeedsMod/Scripts/spell.lua` (hook OnPlaceSpellInputActionTriggered + MarkSpawnedStool), `State.Save.PrivyBuilt`,
  `Config.SPELL_HOOK_ENABLED`, `PATHS.PrivyPieceDataHint/SummonPrivySpellHint/SpellcastingPlace`, folder `RuneSchema/`
  w projekcie. Wszystko przeniesione do `work/old_runeschema/`. `PATHS.StoolPieceData/SummonShelterSpell` zostaly (probe F9).
- `deploy.ps1`: bez parametru -WithRuneSchema; ustawia `RuneSchema : 0` w mods.txt, zmienia `RuneSchema\enabled.txt` na
  `.disabled` (enabled.txt ma pierwszenstwo przed mods.txt), usuwa `RuneSchema\mods\NeedsMod`. Wgrane 15:10; w grze CTRL+R.
- Zapis postaci: linia `PrivyBuilt=` w starych `Saved/<guid>.txt` jest ignorowana (ReadKV), nie trzeba kasowac.

## Postac z wpisami NeedsMod nie wchodzi na serwer bez paka (2026-12-14 16:14) - ROZWIAZANE narzedziem

- Objaw: po dolaczeniu do 4netplayers (vanilla) "corrupted world save" w UI; log klienta: `Connection Failed for reason [CharCantLoad]`,
  `Connection to server has completed [failure] Info[Failed to load character state]`. Lokalny serwer (z pakiem) te sama postac wczytal
  (tylko `Unknown Actor Class in ActorsInteractedWith entry, skipping: BP_Magic_Toaleta_C` - ten wpis jest tolerowany).
- Mechanizm: stan postaci to lokalny JSON `Saved/SaveCharacters/<nazwa>.json` (~70 KB, LZ4 do serwera przy wejsciu, `LoadStateFromJson`
  na serwerze). Po uzyciu toalety/czaru trafiaja do niego: `GameProgress/Progress/ActorsInteractedWith` (klasa aktora),
  `BuildingsUnlocked` (PersistenceID `NeedsModToaleta0000001`), `SpellsUnlocked` i `Spellcasting/SelectedSpells` (48 slotow)
  (`NeedsModSpellToaleta01`). Serwer bez paka nie zna tych ID -> odrzuca cala postac.
- Narzedzie: `python -I tools/clean_character.py <json> [--apply]` - usuwa te wpisy (edycja tekstowa, slot paska czarow -> ""),
  kopia `<json>.<data>.needsmod.bak`, odmawia przy uruchomionej grze. Uzyte 16:3x na Stefan136.json (69795 -> 69673 B).
- Wniosek: dopoki pak nie jest na 4netplayers, kazda sesja z toaleta/czarem (solo albo lokalny serwer) "brudzi" postac i przed
  wejsciem na 4netplayers trzeba ja wyczyscic. Najprosciej: osobna postac do testow moda. Wpis w PLAN-SERWER (S3 ryzyko).
