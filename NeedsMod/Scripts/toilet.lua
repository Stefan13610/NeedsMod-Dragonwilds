-- Toaleta: ulga, gdy gracz odpoczywa (siedzi) na budynku rozpoznanym jako toaleta.
-- Rozpoznanie: nazwa BuildingPieceData / DisplayName ("Toaleta" z paka NeedsMod) albo oznaczenie klawiszem Insert (SpudGuid aktora).
local Config = require("config")
local U = require("util")
local State = require("state")
local E = require("effects")
local Relief = require("relief")

local T = {}

T.MeterValue = nil   -- main podpina function() return Meter.Value() end
local HandledThisSit = false
local LoggedThisSit = false
local Pending = nil

local function PieceOf(actor)
    local piece = U.Get(function() return actor.BuildingPieceData end)
    if U.IsValid(piece) then return piece end
    return nil
end

local function Describe(actor)
    if not U.IsValid(actor) then return "" end
    local piece = PieceOf(actor)
    local display = piece and U.TextToString(U.Get(function() return piece.DisplayName end)) or ""
    local full = piece and U.FullName(piece) or U.FullName(actor)
    return display .. " | " .. full
end

local function ActorGuid(actor)
    return U.Get(function() return U.GuidToString(actor.SpudGuid) end)
end

function T.IsToilet(actor)
    if not U.IsValid(actor) then return false end
    local guid = ActorGuid(actor)
    if guid and State.Save.Marks[guid] then return true end
    local desc = Describe(actor)
    if U.ContainsAnyCI(desc, Config.TOILET_NAME_SUBSTRINGS) then return true end
    if Config.TOILET_SHELTER_COUNTS and U.ContainsAnyCI(desc, Config.TOILET_SHELTER_SUBSTRINGS) then return true end
    return false
end

--- Aktor, na ktorym gracz aktualnie odpoczywa (nil, gdy nie siedzi).
local function RestingOn(pawn)
    local rest = U.Get(function() return pawn.PlayerRestComponent end)
    if not U.IsValid(rest) then return nil end
    local actor = U.Get(function() return rest.CurrentRestingAreaActor end)
    if not U.IsValid(actor) then return nil end
    local resting = U.Get(function() return rest:IsResting() end)
    if resting == false then return nil end
    return actor
end

local function Poll()
    local inWorld, pawn = U.InWorld()
    if not inWorld or not State.Settings.Enabled then return end
    local actor = RestingOn(pawn)
    if not actor then
        HandledThisSit, LoggedThisSit = false, false
        if Pending then Pending:Cancel() Pending = nil end
        return
    end
    local isToilet = T.IsToilet(actor)
    if not LoggedThisSit then
        -- Raz na siadanie: dowod w logu, co gra uznaje za miejsce odpoczynku i czy mod widzi w tym toalete.
        LoggedThisSit = true
        U.Log("toilet: siedzi na [%s] -> %s", Describe(actor), isToilet and "toaleta" or "nie toaleta")
    end
    if HandledThisSit or Pending then return end
    if not isToilet then return end
    if T.MeterValue and T.MeterValue() < Config.TOILET_MIN_METER then
        -- Toaleta rozpoznana, ale licznik za niski: powiedz to raz na siadanie, zeby brak ulgi nie wygladal na blad.
        HandledThisSit = true
        U.Log("toilet: licznik %.1f < %d, bez ulgi", T.MeterValue(), Config.TOILET_MIN_METER)
        E.Notify("Nie musze jeszcze.")
        return
    end
    HandledThisSit = true
    U.Log("toilet: detected [%s], relief in %.1fs", Describe(actor), Config.TOILET_RELIEF_DELAY_SECONDS)
    local target = U.FullName(actor)
    local function stillOnToilet()
        local p = U.GetPawn(); local a = p and RestingOn(p)
        return a ~= nil and U.IsValid(a) and U.FullName(a) == target
    end
    Pending = U.Delay(Config.TOILET_RELIEF_DELAY_SECONDS, function()
        Pending = nil
        if stillOnToilet() then Relief.Trigger("toilet", { stillValid = stillOnToilet }) end
    end)
end

--- Insert: oznacz / odznacz celowany budynek.
function T.ToggleMark()
    local inWorld, pawn = U.InWorld()
    if not inWorld then return end
    local detector = U.Get(function() return pawn.InteractableDetector end)
    local actor = U.Get(function() return detector.CurrentWorldActor end)
    if not U.IsValid(actor) then
        local comp = U.Get(function() return detector.CurrentInteractable end)
        actor = U.Get(function() return comp:GetOwner() end)
    end
    if not U.IsValid(actor) then actor = RestingOn(pawn) end
    if not U.IsValid(actor) then E.Notify("Spojrz na mebel (albo usiadz na nim) i nacisnij Insert.") return end
    local guid = ActorGuid(actor)
    if not guid or not PieceOf(actor) then
        E.Notify("To nie jest budynek: " .. U.ClassName(actor))
        return
    end
    if State.Save.Marks[guid] then
        State.Save.Marks[guid] = nil
        E.Notify("Odznaczono toalete: " .. (Describe(actor):match("^(.-) |") or "?"))
    else
        State.Save.Marks[guid] = true
        E.Notify("Oznaczono jako toalete: " .. (Describe(actor):match("^(.-) |") or "?"))
    end
    State.SaveCharacter(true)
end

--- F10: ulga przy toalecie w zasiegu (celowana albo najblizsza), bez siadania.
function T.UseNearby()
    local inWorld, pawn = U.InWorld()
    if not inWorld or not State.Settings.Enabled then return end
    if T.MeterValue and T.MeterValue() < Config.TOILET_MIN_METER then E.Notify("Nie musze jeszcze.") return end
    local candidates = {}
    local detector = U.Get(function() return pawn.InteractableDetector end)
    local looked = U.Get(function() return detector.CurrentWorldActor end)
    if U.IsValid(looked) then candidates[#candidates + 1] = looked end
    local resting = RestingOn(pawn)
    if resting then candidates[#candidates + 1] = resting end
    local here = U.Get(function() return pawn:K2_GetActorLocation() end)
    for _, actor in ipairs(FindAllOf("BaseBuildingActor") or {}) do candidates[#candidates + 1] = actor end
    local best, bestDist = nil, Config.TOILET_USE_RANGE_CM
    for _, actor in ipairs(candidates) do
        if T.IsToilet(actor) then
            local loc = U.Get(function() return actor:K2_GetActorLocation() end)
            local dist = (here and loc) and math.sqrt((loc.X - here.X) ^ 2 + (loc.Y - here.Y) ^ 2 + (loc.Z - here.Z) ^ 2) or 0
            if dist <= bestDist then best, bestDist = actor, dist end
        end
    end
    if not best then E.Notify("Brak toalety w poblizu.") return end
    U.Log("toilet: use nearby [%s] at %.0f cm", Describe(best), bestDist)
    local function stillNearby()
        local p = U.GetPawn(); local h = p and U.Get(function() return p:K2_GetActorLocation() end)
        local loc = U.IsValid(best) and U.Get(function() return best:K2_GetActorLocation() end)
        if not (h and loc) then return false end
        return math.sqrt((loc.X - h.X) ^ 2 + (loc.Y - h.Y) ^ 2 + (loc.Z - h.Z) ^ 2) <= Config.TOILET_USE_RANGE_CM
    end
    Relief.Trigger("toilet", { stillValid = stillNearby })
end

function T.Install()
    U.Every(Config.TOILET_POLL_SECONDS, function()
        U.Try("toilet poll", Poll)
        return false
    end)
end

return T
