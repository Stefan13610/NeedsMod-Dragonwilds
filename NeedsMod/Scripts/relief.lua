-- Ulga: w toalecie (nagroda), automatyczna przy 100 (kara), reczna (debug).
local Config = require("config")
local U = require("util")
local State = require("state")
local E = require("effects")

local R = {}

R.OnReset = nil   -- meter podpina Meter.Reset
R.OnDrain = nil   -- main podpina function(amount) Meter.Add(-amount, false) end
R.MeterValue = nil
local Busy = false
local Drain = nil  -- uchwyt trwajacej ulgi na toalecie

function R.IsBusy() return Busy end

local function StartCooldown(extra)
    Busy = true
    U.Delay((extra or 0) + Config.RELIEF_COOLDOWN_SECONDS, function() Busy = false end)
end

local function Reset()
    if R.OnReset then R.OnReset() end
end

--- kind: "toilet" | "auto" | "debug"; opts.stillValid() - dla "toilet": czy gracz wciaz jest na toalecie (false = przerwanie).
function R.Trigger(kind, opts)
    if Busy then U.Debug("relief: busy") return false end
    local ok, pawn = U.InWorld()
    if not ok then return false end

    if kind == "auto" then
        U.Log("relief: auto (penalty)")
        E.Notify(Config.FULL_MESSAGE)
        E.Freeze(Config.AUTO_FREEZE_SECONDS)
        E.DrainStamina()
        -- Odpoczynek: na serwerze dedykowanym klient nie zmieni Endurance -> zamiast tego zmeczenie na czas.
        local enduranceChanged = E.AddEndurance(-Config.AUTO_ENDURANCE_PENALTY)
        if not enduranceChanged then E.FatigueFor(Config.AUTO_FATIGUE_SECONDS) end
        StartCooldown(Config.AUTO_FREEZE_SECONDS)
        U.Delay(Config.AUTO_FREEZE_SECONDS, function()
            if enduranceChanged then
                E.Notify(string.format(Config.AFTER_AUTO_MESSAGE, Config.AUTO_ENDURANCE_PENALTY))
            else
                E.Notify(string.format(Config.AFTER_AUTO_FATIGUE_MESSAGE, Config.AUTO_FATIGUE_SECONDS))
            end
        end)
        Reset()
        return true
    end

    if kind == "toilet" then
        -- Ulga trwa: licznik spada TOILET_RELIEF_RATE_PER_SECOND na sekunde; wstanie przerywa (reszta zostaje w liczniku).
        local rate, tick = Config.TOILET_RELIEF_RATE_PER_SECOND, Config.RELIEF_TICK_SECONDS
        local stillValid = opts and opts.stillValid
        Busy = true
        U.Log("relief: toilet start (licznik %.1f, %.0f/s)", R.MeterValue and R.MeterValue() or -1, rate)
        E.Notify(Config.TOILET_START_MESSAGE)
        Drain = U.Every(tick, function()
            if stillValid and not stillValid() then
                Drain = nil
                U.Log("relief: toilet przerwana przy %.1f", R.MeterValue and R.MeterValue() or -1)
                E.Notify(Config.TOILET_INTERRUPTED_MESSAGE)
                StartCooldown(0)
                return true
            end
            if R.OnDrain then R.OnDrain(rate * tick) end
            if not R.MeterValue or R.MeterValue() <= 0 then
                Drain = nil
                U.Log("relief: toilet done")
                local enduranceChanged = E.AddEndurance(Config.TOILET_ENDURANCE_BONUS)
                E.Notify(enduranceChanged and string.format(Config.TOILET_RELIEVED_MESSAGE, Config.TOILET_ENDURANCE_BONUS) or Config.RELIEVED_MESSAGE)
                StartCooldown(0)
                Reset()
                return true
            end
            return false
        end)
        return true
    end

    U.Log("relief: manual")
    E.Notify(Config.RELIEVED_MESSAGE)
    StartCooldown(0)
    Reset()
    return true
end

return R
