-- Diagnostyka paka (CTRL+7): czy gra widzi BUILDPIECE_Toaleta i USD_Toaleta, czy sa odblokowane; jesli nie - odblokowuje
-- (UnlockBuildings / UnlockSpells na ProgressComponent; w swiecie solo gracz jest hostem).
local U = require("util")
local E = require("effects")

local D = {}

local function FindToiletPiece()
    local all = FindAllOf("BuildingPieceData") or {}
    local count, hit = 0, nil
    for _, p in ipairs(all) do
        count = count + 1
        local name = U.Get(function() return p:GetFName():ToString() end) or ""
        if name:find("Toaleta") then hit = p end
    end
    return count, hit
end

local function ProgressOf(pc, pawn)
    local comp = U.Get(function() return pc.ProgressComponent end)
    if U.IsValid(comp) then return comp end
    comp = U.Get(function() return pawn.ProgressComponent end)
    if U.IsValid(comp) then return comp end
    return nil
end

local function FindByName(className, needle)
    local all = FindAllOf(className) or {}
    local hit = nil
    for _, o in ipairs(all) do
        local name = U.Get(function() return o:GetFName():ToString() end) or ""
        if name:find(needle) then hit = o end
    end
    return #all, hit
end

local function Contains(list, obj)
    for _, b in ipairs(list) do
        if U.IsValid(b) and U.FullName(b) == U.FullName(obj) then return true end
    end
    return false
end

--- Budynek: czy istnieje i czy odblokowany; gdy nie - UnlockBuildings.
local function CheckBuilding(comp)
    local count, piece = FindToiletPiece()
    U.Log("diag: BuildingPieceData obiektow=%d, toaleta=%s", count, piece and U.FullName(piece) or "BRAK")
    if not piece then return "budynek: BRAK (pak?)" end
    local unlocked = U.ArrayToTable(U.Get(function() return comp.BuildingsUnlocked end))
    if Contains(unlocked, piece) then return "budynek: OK" end
    local ok, err = pcall(function() comp:UnlockBuildings({ piece }) end)
    U.Log("diag: UnlockBuildings -> %s %s", tostring(ok), tostring(err))
    return ok and "budynek: odblokowano" or "budynek: blad odblokowania"
end

--- Czar: czy USD_Toaleta istnieje i czy odblokowany; gdy nie - UnlockSpells.
local function CheckSpell(comp)
    local count, spell = FindByName("UtilitySpellData", "Toaleta")
    U.Log("diag: UtilitySpellData obiektow=%d, czar=%s", count, spell and U.FullName(spell) or "BRAK")
    local cdo = StaticFindObject("/Script/Dominion.Default__UtilitySpellData")
    U.Log("diag: CDO UtilitySpellData bNeedsUnlocking=%s", tostring(U.Get(function() return cdo.bNeedsUnlocking end)))
    if not spell then return "czar: BRAK (pak?)" end
    U.Log("diag: czar bNeedsUnlocking=%s cooldown=%s", tostring(U.Get(function() return spell.bNeedsUnlocking end)), tostring(U.Get(function() return spell.CooldownDuration end)))
    local unlocked = {}
    pcall(function() comp.SpellsUnlocked:ForEach(function(_, elem) local v = elem pcall(function() v = elem:get() end) unlocked[#unlocked + 1] = v end) end)
    if Contains(unlocked, spell) then return "czar: OK" end
    local ok, err = pcall(function() comp:UnlockSpells({ spell }) end)
    U.Log("diag: UnlockSpells -> %s %s", tostring(ok), tostring(err))
    return ok and "czar: odblokowano" or "czar: blad odblokowania"
end

local function Vec(v)
    if not v then return "?" end
    local x, y, z = U.Get(function() return v.X end), U.Get(function() return v.Y end), U.Get(function() return v.Z end)
    return string.format("(%.2f, %.2f, %.2f)", x or 0, y or 0, z or 0)
end

--- Zrzut komponentow siatek aktorow toalety (budynek i czar) oraz ISM z beczka: co gra renderuje i w jakiej skali.
--- Tylko odczyt wlasciwosci + funkcje na komponentach nalezacych do aktorow toalety w swiecie (wersja z 13:47 wolala
--- K2_GetComponentScale na kazdym StaticMeshComponent w pamieci, takze na szablonach bez swiata -> crash gry).
local function OuterChain(c)
    local names = {}
    local o = U.Get(function() return c:GetOuter() end)
    for _ = 1, 3 do
        if not U.IsValid(o) then break end
        names[#names + 1] = U.ClassName(o)
        o = U.Get(function() return o:GetOuter() end)
    end
    return table.concat(names, "/")
end

local function DumpMeshes()
    local n = 0
    for _, className in ipairs({ "StaticMeshComponent", "InstancedStaticMeshComponent" }) do
        for _, c in ipairs(FindAllOf(className) or {}) do
            if U.IsValid(c) then
                local chain = OuterChain(c)
                local mesh = U.Get(function() return c.StaticMesh end)
                local meshName = U.IsValid(mesh) and (U.Get(function() return mesh:GetFName():ToString() end) or "?") or "nil"
                if chain:find("Toaleta") or meshName == "SM_Garou_Barrel_Open" then
                    n = n + 1
                    local cname = U.Get(function() return c:GetFName():ToString() end) or "?"
                    local rel = U.Get(function() return c.RelativeScale3D end)
                    local loc = U.Get(function() return c.RelativeLocation end)
                    local hidden = U.Get(function() return c.bHiddenInGame end)
                    local vis = U.Get(function() return c.bVisible end)
                    local inst = (className == "InstancedStaticMeshComponent") and U.Get(function() return c.PerInstanceSMData:GetArrayNum() end) or "-"
                    local wscale, wloc = nil, nil
                    if chain:find("Toaleta") and chain:find("Level/World") then   -- tylko komponenty aktorow w swiecie (szablony = crash)
                        wscale = U.Get(function() return c:K2_GetComponentScale() end)
                        wloc = U.Get(function() return c:K2_GetComponentLocation() end)
                    end
                    U.Log("diag: mesh outer=%s comp=%s [%s] mesh=%s relScale=%s relLoc=%s worldScale=%s worldLoc=%s bVisible=%s bHiddenInGame=%s instances=%s full=%s",
                        chain, cname, className, meshName, Vec(rel), Vec(loc), Vec(wscale), Vec(wloc), tostring(vis), tostring(hidden), tostring(inst), U.FullName(c))
                end
            end
        end
    end
    for _, cls in ipairs({ "BP_BaseBuilding_Toaleta_C", "BP_Magic_Toaleta_C", "BP_SpellPlacementVisualizer_Toaleta_C" }) do
        for _, a in ipairs(FindAllOf(cls) or {}) do
            local full = U.FullName(a)
            if U.IsValid(a) and full:find("PersistentLevel") then
                local loc = U.Get(function() return a:K2_GetActorLocation() end)
                local scale = U.Get(function() return a:GetActorScale3D() end)
                U.Log("diag: actor %s loc=%s scale=%s", full, Vec(loc), Vec(scale))
            end
        end
    end
    return n
end

function D.Run()
    local inWorld, pawn = U.InWorld()
    if not inWorld then E.Notify("Diag: nie w swiecie") return end
    local comp = ProgressOf(U.GetPC(), pawn)
    if not comp then E.Notify("Diag: brak ProgressComponent") return end
    local b = CheckBuilding(comp)
    local s = CheckSpell(comp)
    local m = DumpMeshes()
    E.Notify("Diag: " .. b .. " | " .. s .. " | siatki toalety: " .. tostring(m))
end

return D
