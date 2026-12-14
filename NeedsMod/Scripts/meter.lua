-- Licznik pecherza 0-100: wzrost w czasie, skoki po piciu/jedzeniu, progi -> spowolnienie i komunikaty.
local Config = require("config")
local U = require("util")
local State = require("state")
local E = require("effects")
local Relief = require("relief")

local Meter = {}

Meter.OnChanged = nil   -- hud: fn(value)
local LastHyd, LastSus = nil, nil
local LastMaxHyd, LastMaxSus = nil, nil
local CurrentStageName = nil
local WasInWorld = false

function Meter.Value() return State.Save.Value end

local function Stage(value)
    local result = nil
    for _, t in ipairs(Config.THRESHOLDS) do
        if value >= t.Value then result = t else break end
    end
    return result
end

local function UpdateEffects(announce)
    local stage = Stage(State.Save.Value)
    E.ApplyStage(stage)
    local name = stage and stage.Name or nil
    if name ~= CurrentStageName then
        CurrentStageName = name
        if stage and announce then E.Notify(stage.Message) end
    end
    if Meter.OnChanged then pcall(Meter.OnChanged, State.Save.Value) end
end

function Meter.Set(value, announce)
    State.Save.Value = U.Clamp(value, 0, Config.METER_MAX)
    UpdateEffects(announce ~= false)
    if State.Save.Value >= Config.METER_MAX and State.Settings.Enabled then
        if State.Settings.AutoRelief then
            Relief.Trigger("auto")
        else
            -- bez auto-ulgi licznik stoi na 100 (spowolnienie zostaje)
            State.Save.Value = Config.METER_MAX
        end
    end
end

function Meter.Add(amount, announce)
    if amount == 0 then return end
    Meter.Set(State.Save.Value + amount, announce)
end

function Meter.Reset()
    CurrentStageName = nil
    Meter.Set(0, false)
    State.SaveCharacter(true)
end

local function ForgetBaselines()
    LastHyd, LastSus, LastMaxHyd, LastMaxSus = nil, nil, nil, nil
end

--- Skok statystyki (picie/jedzenie) -> procent maksimum -> licznik.
local function TrackStat(current, max, last, lastMax, factor, label)
    if current == nil or max == nil or max <= 0 then return current, max end
    if last ~= nil and lastMax ~= nil then
        local delta = (current - last) / max * 100
        if delta >= Config.DELTA_MIN_PERCENT and not Relief.IsBusy() then
            local gain = delta * factor * State.Rate()
            U.Log("%s +%.1f%% -> meter +%.1f", label, delta, gain)
            Meter.Add(gain)
        end
    end
    return current, max
end

function Meter.Tick()
    local inWorld, pawn = U.InWorld()
    if not inWorld then
        if WasInWorld then
            WasInWorld = false
            ForgetBaselines()
            State.LeaveWorld()
            E.ClearAll()
            CurrentStageName = nil
        end
        return
    end
    if not WasInWorld then
        WasInWorld = true
        ForgetBaselines()
    end
    if State.LoadCharacter() then
        CurrentStageName = nil
        UpdateEffects(false)
    end
    if not State.Settings.Enabled then return end
    if U.IsDead(pawn) then ForgetBaselines() return end

    local hyd = U.Get(function() return pawn.HydrationComponent.CurrentHydration end)
    local hydMax = U.Get(function() return pawn.HydrationComponent.CurrentMaxHydration end)
    local sus = U.Get(function() return pawn.SustenanceComponent.CurrentSustenance end)
    local susMax = U.Get(function() return pawn.SustenanceComponent.CurrentMaxSustenance end)
    LastHyd, LastMaxHyd = TrackStat(hyd, hydMax, LastHyd, LastMaxHyd, Config.DRINK_FACTOR, "drink")
    LastSus, LastMaxSus = TrackStat(sus, susMax, LastSus, LastMaxSus, Config.EAT_FACTOR, "eat")

    if not Relief.IsBusy() then
        Meter.Add(Config.RISE_PER_MINUTE / 60 * Config.TICK_SECONDS * State.Rate())
    end
    State.SaveCharacter(false)
    U.Debug("meter %.1f (hyd %s/%s sus %s/%s)", State.Save.Value, tostring(hyd), tostring(hydMax), tostring(sus), tostring(susMax))
end

function Meter.Text()
    return string.format("Pecherz: %d%% (tempo %.1fx)", math.floor(State.Save.Value + 0.5), State.Rate())
end

--- Zmiana ustawien (wlaczenie/wylaczenie): odswiez efekty bez komunikatow.
function Meter.Refresh()
    if not State.Settings.Enabled then
        E.ClearAll()
        if Meter.OnChanged then pcall(Meter.OnChanged, State.Save.Value) end
        return
    end
    UpdateEffects(false)
end

return Meter
