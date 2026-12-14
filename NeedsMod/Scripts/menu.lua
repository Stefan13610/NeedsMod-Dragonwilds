-- Panel ustawien (F7) - tekst w pasku HUD + przelaczniki CTRL+1..5.
local Config = require("config")
local U = require("util")
local State = require("state")
local HUD = require("hud")
local Meter = require("meter")
local E = require("effects")

local M = {}
local Open = false

local function OnOff(v) return v and "WL" or "wyl" end

function M.PanelText()
    local s = State.Settings
    return table.concat({
        string.format("NeedsMod %s  [F7 zamknij]", Config.VERSION),
        string.format("F6  Mod: %s", OnOff(s.Enabled)),
        string.format("C+1 Pierscien: %s", OnOff(s.ShowRing)),
        string.format("C+2 Spowolnienie: %s", OnOff(s.Slow)),
        string.format("C+3 Auto-ulga z kara: %s", OnOff(s.AutoRelief)),
        string.format("C+4 Komunikaty gry: %s", OnOff(s.GameNotify)),
        string.format("C+5 Tempo: %.1fx", State.Rate()),
        string.format("C+6 Kara staminy (zmeczenie): %s", OnOff(s.Fatigue)),
        "C+7 Diagnostyka paka (toaleta + czar), odblokowuje",
        "F8 wartosc | F10 uzyj toalety | Insert oznacz toalete",
        U.PerfReport(false),
    }, "\n")
end

local function Refresh()
    State.SaveSettings()
    Meter.Refresh()
    if Open then HUD.SetPanel(M.PanelText()) end
end

function M.Toggle()
    Open = not Open
    HUD.SetPanel(Open and M.PanelText() or nil)
    if Open and not HUD.IsBuilt() then U.Log("panel:\n%s", M.PanelText()) end
end

function M.ToggleSetting(key, label)
    State.Settings[key] = not State.Settings[key]
    Refresh()
    E.Notify(string.format("%s: %s", label, OnOff(State.Settings[key])))
end

function M.ToggleMod()
    State.Settings.Enabled = not State.Settings.Enabled
    Refresh()
    E.Notify(State.Settings.Enabled and "NeedsMod wlaczony" or "NeedsMod wylaczony")
    if not State.Settings.Enabled then E.ClearAll() end
end

function M.CycleRate()
    State.Settings.RateIndex = (State.Settings.RateIndex % #Config.RATE_STEPS) + 1
    Refresh()
    E.Notify(string.format("Tempo: %.1fx", State.Rate()))
end

return M
