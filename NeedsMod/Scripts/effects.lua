-- Efekty na graczu: spowolnienie, blokada sprintu/skoku, zmeczenie (efekt gry), blokada ruchu, kara/bonus odpoczynku,
-- komunikaty. Uwaga (serwer dedykowany): statystyki Endurance/Stamina sa po stronie serwera - klient moze je zmienic
-- tylko lokalnie. Dzialaja na pewno: blokady wejscia (sprint, skok, zamrozenie) i spowolnienie w trybie "input".
local Config = require("config")
local U = require("util")
local State = require("state")
local Movement = require("movement")

local E = {}

E.Listeners = { Message = nil }   -- hud podpina sie tu (E.Listeners.Message = fn(text))

local SLOW = "bladder"
local FREEZE = "freeze"
local FrozenPawn = nil
local FreezeTimer = nil

-- ---------------------------------------------------------------- komunikaty
function E.Notify(text)
    if not text or text == "" then return end
    U.Log("msg: %s", text)
    if E.Listeners.Message then pcall(E.Listeners.Message, text) end
    if not State.Settings.GameNotify then return end
    local pc = U.GetPC()
    if not pc then return end
    local ok = pcall(function()
        pc:Client_DisplayTextNotification({ TagName = FName(Config.GAME_NOTIFY_TAG) }, FText(text))
    end)
    if not ok then U.Debug("Client_DisplayTextNotification failed") end
end

-- ---------------------------------------------------------------- blokady gry (inhibitory, lokalne na kliencie)
-- USprintComponent:AddSprintInhibitor / UDominionMovementComponent:AddJumpInhibitor z obiektem-kluczem.
-- Klient bez sprintu nie prosi serwera o sprint, wiec blokada dziala takze na serwerze dedykowanym.
local Inhibit = { Sprint = nil, Jump = nil }   -- { Pawn = ..., Locker = ... } gdy zalozona

local function NewLocker(pawn)
    local class = StaticFindObject(Config.PATHS.PlainObjectClass)
    if U.IsValid(class) then
        local obj = U.Get(function() return StaticConstructObject(class, pawn, U.UniqueName("Locker")) end)
        if U.IsValid(obj) then return obj end
    end
    return pawn
end

local function SprintComponent(pawn)
    local comp = U.Get(function() return pawn.SprintComponent end)
    if not U.IsValid(comp) then comp = U.Get(function() return pawn:GetSprintComponent() end) end
    if U.IsValid(comp) then return comp end
    return nil
end

local function SetSprintBlocked(pawn, blocked)
    local active = Inhibit.Sprint
    if blocked and active and U.IsValid(active.Pawn) and U.FullName(active.Pawn) == U.FullName(pawn) then return end
    if not blocked and not active then return end
    local comp = SprintComponent(pawn)
    if not comp then
        if blocked then U.Debug("sprint: SprintComponent not found") end
        Inhibit.Sprint = nil
        return
    end
    if blocked then
        local locker = NewLocker(pawn)
        local ok, err = pcall(function() comp:AddSprintInhibitor(locker) end)
        pcall(function() comp:ForceStopWantsToSprint() end)
        -- Nieudane wywolanie tez zapamietujemy (Failed), zeby nie probowac i nie logowac co tick.
        Inhibit.Sprint = { Pawn = pawn, Locker = locker, Failed = not ok }
        U.Log("sprint: blokada -> %s %s", tostring(ok), ok and "" or tostring(err))
    else
        Inhibit.Sprint = nil
        if active.Failed then return end
        local ok, err = pcall(function() comp:RemoveSprintInhibitor(active.Locker) end)
        U.Log("sprint: odblokowany -> %s %s", tostring(ok), ok and "" or tostring(err))
    end
end

local function SetJumpBlocked(pawn, blocked)
    local active = Inhibit.Jump
    if blocked and active and U.IsValid(active.Pawn) and U.FullName(active.Pawn) == U.FullName(pawn) then return end
    if not blocked and not active then return end
    local comp = U.GetMovement(pawn)
    if not comp then Inhibit.Jump = nil return end
    if blocked then
        local locker = NewLocker(pawn)
        local ok, err = pcall(function() comp:AddJumpInhibitor(locker) end)
        Inhibit.Jump = { Pawn = pawn, Locker = locker, Failed = not ok }
        U.Log("jump: blokada -> %s %s", tostring(ok), ok and "" or tostring(err))
    else
        Inhibit.Jump = nil
        if active.Failed then return end
        local ok, err = pcall(function() comp:RemoveJumpInhibitor(active.Locker) end)
        U.Log("jump: odblokowany -> %s %s", tostring(ok), ok and "" or tostring(err))
    end
end

-- ---------------------------------------------------------------- zmeczenie (efekt gry z poziomow Endurance)
-- Gra przy niskim odpoczynku naklada GE (np. GE_ModifyMaxStamina) z EnduranceComponent.EnduranceEffectLevels.
-- Pozyczamy te same obiekty GE i nakladamy je przez UDominionGameplayEffectsComponent (zdejmujemy po uchwycie).
local Fatigue = { Reasons = {}, Handles = nil, PawnName = nil, Timer = nil }

local function GameplayEffects(pawn)
    local gec = U.Get(function() return pawn.GameplayEffectsComponent end)
    if not U.IsValid(gec) then gec = U.Get(function() return pawn.StaminaComponent.GameplayEffectsComponent end) end
    if U.IsValid(gec) then return gec end
    return nil
end

local function MaxStamina(pawn)
    return U.Get(function() return pawn.StaminaComponent:GetMaxStamina() end)
end

local function FindFatigueGEs(pawn)
    local endu = U.Get(function() return pawn.EnduranceComponent end)
    if not U.IsValid(endu) then return {} end
    local found, seen = {}, {}
    for _, level in ipairs(U.ArrayToTable(U.Get(function() return endu.EnduranceEffectLevels end))) do
        for _, spec in ipairs(U.ArrayToTable(U.Get(function() return level.GameplayEffectsToApply end))) do
            local ge = U.Get(function() return spec.Effect end)
            if U.IsValid(ge) then
                local full = U.FullName(ge)
                if not seen[full] and U.ContainsAnyCI(full, Config.FATIGUE_GE_SUBSTRINGS) then
                    seen[full] = true
                    found[#found + 1] = ge
                end
            end
        end
    end
    return found
end

local function ApplyFatigue(pawn)
    local name = U.FullName(pawn)
    if Fatigue.Handles and Fatigue.PawnName == name then return end
    -- Brak komponentu/efektu: zapamietaj pusty wynik dla tego pawna (bez ponawiania i logu co tick).
    local gec = GameplayEffects(pawn)
    if not gec then
        U.Log("fatigue: brak GameplayEffectsComponent")
        Fatigue.Handles, Fatigue.PawnName = {}, name
        return
    end
    local ges = FindFatigueGEs(pawn)
    if #ges == 0 then
        U.Log("fatigue: brak GE z EnduranceEffectLevels pasujacego do [%s]", table.concat(Config.FATIGUE_GE_SUBSTRINGS, ","))
        Fatigue.Handles, Fatigue.PawnName = {}, name
        return
    end
    local before = MaxStamina(pawn)
    local handles = {}
    for _, ge in ipairs(ges) do
        local ok, handle = pcall(function() return gec:InstantiateGameplayEffectFromSpec({ Effect = ge }, nil, true) end)
        if not ok or handle == nil then
            U.Log("fatigue: InstantiateGameplayEffectFromSpec nie zadzialal (%s), probuje klasy", tostring(handle))
            ok, handle = pcall(function() return gec:InstantiateGameplayEffect(ge:GetClass(), nil, true) end)
        end
        if ok and handle ~= nil then
            local ok2, err = pcall(function() gec:ApplyGameplayEffect(pawn, pawn, handle, true) end)
            U.Log("fatigue: ApplyGameplayEffect %s -> %s %s", U.FullName(ge), tostring(ok2), ok2 and "" or tostring(err))
            if ok2 then handles[#handles + 1] = handle end
        else
            U.Log("fatigue: nie udalo sie utworzyc efektu %s: %s", U.FullName(ge), tostring(handle))
        end
    end
    Fatigue.Handles, Fatigue.PawnName = handles, name
    U.Delay(0.5, function()
        U.Log("fatigue: max stamina %s -> %s (%d efekt/y)", tostring(before), tostring(MaxStamina(pawn)), #handles)
    end)
end

local function RemoveFatigue()
    if Fatigue.Handles then
        local pawn = U.GetPawn()
        local gec = pawn and GameplayEffects(pawn) or nil
        local removed = 0
        for _, h in ipairs(Fatigue.Handles) do
            if gec and pcall(function() gec:RemoveGameplayEffect(h) end) then removed = removed + 1 end
        end
        U.Log("fatigue: zdjeto %d/%d efekt(ow)", removed, #Fatigue.Handles)
    end
    Fatigue.Handles, Fatigue.PawnName = nil, nil
end

local function UpdateFatigue()
    local want = next(Fatigue.Reasons) ~= nil
    local pawn = want and U.GetPawn() or nil
    if pawn then
        if Fatigue.Handles and Fatigue.PawnName ~= U.FullName(pawn) then Fatigue.Handles = nil end  -- nowy pawn: stare uchwyty martwe
        ApplyFatigue(pawn)
    elseif not want then
        RemoveFatigue()
    end
end

--- Wlacz/wylacz zmeczenie z danego powodu ("stage" = prog licznika, "accident" = kara po wpadce).
function E.SetFatigue(reason, on)
    if (Fatigue.Reasons[reason] ~= nil) == (on == true) then
        if on then UpdateFatigue() end   -- ponowne nalozenie po zmianie pawna
        return
    end
    Fatigue.Reasons[reason] = on and true or nil
    UpdateFatigue()
end

--- Zmeczenie na `seconds` (zastepuje kare odpoczynku, gdy serwer nie przyjmuje zmiany Endurance).
function E.FatigueFor(seconds)
    if Fatigue.Timer then Fatigue.Timer:Cancel() end
    E.SetFatigue("accident", true)
    Fatigue.Timer = U.Delay(seconds, function()
        Fatigue.Timer = nil
        E.SetFatigue("accident", false)
    end)
end

-- ---------------------------------------------------------------- prog licznika -> komplet efektow
--- stage: tabela z Config.THRESHOLDS albo nil.
function E.ApplyStage(stage)
    local on = stage ~= nil and State.Settings.Enabled
    local slowOn = on and State.Settings.Slow
    if slowOn then Movement.Set(SLOW, stage.SlowMultiplier) else Movement.Clear(SLOW) end
    local pawn = U.GetPawn()
    if pawn then
        SetSprintBlocked(pawn, slowOn and stage.BlockSprint == true)
        SetJumpBlocked(pawn, slowOn and stage.BlockJump == true)
    end
    E.SetFatigue("stage", on and State.Settings.Fatigue and stage.Fatigue == true)
end

-- ---------------------------------------------------------------- blokada ruchu
local function Unfreeze()
    if FreezeTimer then FreezeTimer:Cancel() FreezeTimer = nil end
    local pawn = FrozenPawn
    FrozenPawn = nil
    if U.IsValid(pawn) then
        local comp = U.GetMovement(pawn)
        if comp then pcall(function() comp:UnFreezeCharacter(pawn) end) end
    end
    Movement.Clear(FREEZE)
end

--- Zamraza gracza na `seconds` (FreezeCharacter z lockerem = pawn; fallback mnoznik 0).
function E.Freeze(seconds)
    local pawn = U.GetPawn()
    if not pawn then return end
    Unfreeze()
    FrozenPawn = pawn
    local comp = U.GetMovement(pawn)
    local ok = comp ~= nil and pcall(function() comp:FreezeCharacter(pawn) end)
    if not ok then
        U.Debug("FreezeCharacter unavailable, movement fallback")
        Movement.Set(FREEZE, 0.0)
    end
    pcall(function() comp:StopMovementImmediately() end)
    FreezeTimer = U.Delay(seconds, Unfreeze)
end

function E.Unfreeze() Unfreeze() end

-- ---------------------------------------------------------------- odpoczynek (Endurance) i stamina
--- Zwraca true tylko, gdy wartosc faktycznie sie zmienila (klient serwera dedykowanego: wywolanie ok, ale bez skutku).
function E.AddEndurance(delta)
    local pawn = U.GetPawn()
    if not pawn then return false end
    local comp = U.Get(function() return pawn.EnduranceComponent end)
    if not U.IsValid(comp) then U.Log("EnduranceComponent not found") return false end
    local before = U.Get(function() return comp.CurrentEndurance end)
    local ok = pcall(function() comp:AddEndurance(delta, 0.0) end)
    local after = U.Get(function() return comp.CurrentEndurance end)
    local changed = ok and type(before) == "number" and type(after) == "number" and math.abs(after - before) > 1e-3
    U.Log("endurance %+d: %s -> %s (call ok=%s, zmiana=%s)", delta, tostring(before), tostring(after), tostring(ok), tostring(changed))
    return changed
end

--- Zbija stamine (domyslnie cala). Lokalna wartosc na kliencie; serwer moze ja odswiezyc.
function E.DrainStamina(amount)
    local pawn = U.GetPawn()
    local st = pawn and U.Get(function() return pawn.StaminaComponent end) or nil
    if not U.IsValid(st) then U.Log("StaminaComponent not found") return false end
    amount = amount or U.Get(function() return st:GetMaxStamina() end) or 100
    local before = U.Get(function() return st:GetStamina() end)
    local ok, err = pcall(function() st:DecreaseStamina(amount) end)
    U.Delay(0.3, function()
        U.Log("stamina -%.0f: %s -> %s (call ok=%s %s)", amount, tostring(before), tostring(U.Get(function() return st:GetStamina() end)),
            tostring(ok), ok and "" or tostring(err))
    end)
    return ok
end

--- Wylaczenie moda / wyjscie ze swiata: zdejmij wszystko.
function E.ClearAll()
    Unfreeze()
    Movement.ClearAll()
    local pawn = U.GetPawn()
    if pawn then
        SetSprintBlocked(pawn, false)
        SetJumpBlocked(pawn, false)
    else
        Inhibit.Sprint, Inhibit.Jump = nil, nil
    end
    if Fatigue.Timer then Fatigue.Timer:Cancel() Fatigue.Timer = nil end
    Fatigue.Reasons = {}
    RemoveFatigue()
end

return E
