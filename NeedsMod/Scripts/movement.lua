-- Nazwane mnozniki predkosci gracza (spowolnienie, blokada). Efektywny = najmniejszy z aktywnych.
-- Tryby (Config.MOVEMENT_MODE):
--  "input"      - MaxAcceleration + MovementSpeedMultiplier razem. Klient serwera dedykowanego nie moze sam zwolnic
--                 (serwer liczy ruch po swojemu i koryguje pozycje), ale przyspieszenie wyslane w ruchu (= wejscie
--                 gracza) serwer przyjmuje: mniejsze MaxAcceleration = "mniej wychylona galka" po stronie serwera
--                 (AnalogInputModifier), a mnoznik po stronie klienta wyrownuje predkosc lokalna z serwerowa.
--  "multiplier" - tylko DominionMovementComponent.MovementSpeedMultiplier (wystarcza w singleplayer / jako host).
--  "legacy"     - MaxWalkSpeed.
-- Gra moze nadpisac wartosci (atrybuty, sprint) - re-apply co MOVEMENT_REAPPLY_SECONDS; baza = wartosc wpisana przez gre.
-- Co MOVEMENT_LOG_SECONDS w czasie spowolnienia: log z wartosciami i realna predkoscia (dowod, czy serwer koryguje).
local Config = require("config")
local U = require("util")

local M = {}

local Modifiers = {}
local Refresh = nil
local Props = {}        -- nazwa -> { Base = wartosc gry, LastSet = nasz wpis, Missing = bool }
local LastLog = 0

local MODE_PROPS = {
    input      = { "MaxAcceleration", "MovementSpeedMultiplier" },
    multiplier = { "MovementSpeedMultiplier" },
    legacy     = { "MaxWalkSpeed" },
}

local function PropNames()
    return MODE_PROPS[Config.MOVEMENT_MODE] or MODE_PROPS.multiplier
end

local function Effective()
    local mult = 1.0
    for _, v in pairs(Modifiers) do if v < mult then mult = v end end
    return mult
end

local function Read(comp, name)
    return U.Get(function() return comp[name] end)
end

local function Write(comp, name, value)
    return pcall(function() comp[name] = value end)
end

local function ApplyProp(comp, name, mult)
    local p = Props[name]
    if not p then p = {} Props[name] = p end
    local current = Read(comp, name)
    if type(current) ~= "number" then
        if not p.Missing then
            p.Missing = true
            U.Log("movement: brak wlasciwosci %s (tryb %s)", name, Config.MOVEMENT_MODE)
        end
        return
    end
    p.Missing = false
    if mult >= 1.0 then
        if p.Base ~= nil and p.LastSet ~= nil and math.abs(current - p.LastSet) < 1e-4 then Write(comp, name, p.Base) end
        p.Base, p.LastSet = nil, nil
        return
    end
    -- Gra zmienila wartosc (nie nasza) -> nowa baza.
    if p.Base == nil or p.LastSet == nil or math.abs(current - p.LastSet) > 1e-4 then p.Base = current end
    local target = p.Base * mult
    if math.abs(current - target) > 1e-4 then
        if Write(comp, name, target) then p.LastSet = target end
    else
        p.LastSet = target
    end
end

local function Speed(pawn)
    local v = U.Get(function() return pawn:GetVelocity() end)
    if type(v) ~= "table" and type(v) ~= "userdata" then return nil end
    local x, y = U.Get(function() return v.X end), U.Get(function() return v.Y end)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return math.sqrt(x * x + y * y)
end

local function Telemetry(pawn, comp, mult)
    if os.clock() - LastLog < Config.MOVEMENT_LOG_SECONDS then return end
    LastLog = os.clock()
    local parts = {}
    for _, name in ipairs(PropNames()) do
        local p = Props[name] or {}
        local cur = Read(comp, name)
        parts[#parts + 1] = string.format("%s=%s (baza %s)", name, tostring(cur), tostring(p.Base))
    end
    local speed = Speed(pawn)
    local minAnalog = Read(comp, "MinAnalogWalkSpeed")
    U.Log("movement: eff %.2f | %s | predkosc %s cm/s | MinAnalogWalkSpeed=%s", mult, table.concat(parts, " "),
        speed and string.format("%.0f", speed) or "?", tostring(minAnalog))
end

local function Apply()
    local pawn = U.GetPawn()
    local comp = pawn and U.GetMovement(pawn) or nil
    if not comp then return end
    local mult = Effective()
    for _, name in ipairs(PropNames()) do ApplyProp(comp, name, mult) end
    if mult < 1.0 then Telemetry(pawn, comp, mult) end
end

local function EnsureRefresh()
    local any = next(Modifiers) ~= nil
    if any and not Refresh then
        Refresh = U.Every(Config.MOVEMENT_REAPPLY_SECONDS, function() Apply() return false end)
    elseif not any and Refresh then
        Refresh:Cancel()
        Refresh = nil
    end
end

function M.Set(name, mult)
    if Modifiers[name] == mult then return end
    Modifiers[name] = mult
    U.Log("movement: %s = %.2f (efektywnie %.2f, tryb %s)", name, mult, Effective(), Config.MOVEMENT_MODE)
    LastLog = 0
    Apply()
    EnsureRefresh()
end

function M.Clear(name)
    if Modifiers[name] == nil then return end
    Modifiers[name] = nil
    U.Log("movement: %s zdjety (efektywnie %.2f)", name, Effective())
    Apply()
    EnsureRefresh()
end

function M.ClearAll()
    Modifiers = {}
    Apply()
    EnsureRefresh()
end

function M.Has(name) return Modifiers[name] ~= nil end
function M.Effective() return Effective() end

--- Po zmianie swiata/pawna: zapomnij bazy (nowy komponent).
function M.ResetCache()
    Props = {}
end

return M
