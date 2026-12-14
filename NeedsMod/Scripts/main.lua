-- NeedsMod dla RuneScape: Dragonwilds (UE4SS Lua). Tylko okablowanie - logika w pozostalych modulach.
local Config = require("config")
local U = require("util")
local State = require("state")
local E = require("effects")
local Movement = require("movement")
local Meter = require("meter")
local Relief = require("relief")
local HUD = require("hud")
local Toilet = require("toilet")
local Menu = require("menu")
local Probe = require("probe")

U.StartScheduler()
State.LoadSettings()

Relief.OnReset = Meter.Reset
Relief.OnDrain = function(amount) Meter.Add(-amount, false) end
Relief.MeterValue = Meter.Value
Meter.OnChanged = HUD.Update
Toilet.MeterValue = Meter.Value
E.Listeners.Message = HUD.ShowMessage

HUD.Install()
Toilet.Install()

U.Try("hook ClientRestart (movement)", function()
    RegisterHook(Config.PATHS.ClientRestart, function() Movement.ResetCache() end)
end)

-- Co 2 min: koszt moda do logu (dowod przy podejrzeniu lagow). Reset okna po kazdym raporcie.
U.Every(120, function() U.Log("perf: %s", U.PerfReport(true)) end)

U.Every(Config.TICK_SECONDS, function()
    U.Try("meter tick", Meter.Tick)
    return false
end)

local Actions = {
    ToggleMod   = Menu.ToggleMod,
    TogglePanel = Menu.Toggle,
    ShowValue   = function() E.Notify(Meter.Text()) end,
    Probe       = Probe.Run,
    MarkToilet  = Toilet.ToggleMark,
    UseToilet   = Toilet.UseNearby,
}
for name, key in pairs(Config.KEYS) do
    if Actions[name] then RegisterKeyBind(key, U.OnGameThread("key " .. name, Actions[name])) end
end

local CtrlActions = {
    ToggleRing    = function() Menu.ToggleSetting("ShowRing", "Pierscien") end,
    ToggleSlow    = function() Menu.ToggleSetting("Slow", "Spowolnienie") end,
    ToggleAuto    = function() Menu.ToggleSetting("AutoRelief", "Auto-ulga") end,
    ToggleNotify  = function() Menu.ToggleSetting("GameNotify", "Komunikaty gry") end,
    CycleRate     = Menu.CycleRate,
    ToggleFatigue = function() Menu.ToggleSetting("Fatigue", "Kara staminy") end,
    DiagPak       = function() require("diag").Run() end,
    DebugRelief   = function() if Config.DEBUG_KEYS then Relief.Trigger("debug") else E.Notify(Config.NO_MANUAL_RELIEF_MESSAGE) end end,
    DebugIncrease = function() Meter.Add(15) E.Notify(Meter.Text()) end,
}
for name, key in pairs(Config.KEYS_CTRL) do
    if CtrlActions[name] then RegisterKeyBind(key, { ModifierKey.CONTROL }, U.OnGameThread("key ctrl " .. name, CtrlActions[name])) end
end

U.Log("v%s loaded (dir: %s, movement: %s, enabled: %s)", Config.VERSION, U.ModDir(), Config.MOVEMENT_MODE, tostring(State.Settings.Enabled))
