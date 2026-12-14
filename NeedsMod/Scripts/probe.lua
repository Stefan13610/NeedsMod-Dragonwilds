-- F9: diagnostyka do pliku NeedsMod/probe_<czas>.txt (nazwy, ktorych nie da sie odczytac z dumpu offline).
local Config = require("config")
local U = require("util")
local HUD = require("hud")

local P = {}

local function SoftPath(v)
    if v == nil then return "nil" end
    local s = U.Get(function() return v.AssetPath.PackageName:ToString() .. "." .. v.AssetPath.AssetName:ToString() end)
    if s and s ~= "None.None" then return s end
    s = U.Get(function() return v.AssetPathName:ToString() end)
    if s then return s end
    s = U.Get(function() return v:ToString() end)
    if s then return s end
    return "<" .. type(v) .. ">"
end

local function TagName(tag)
    return U.Get(function() return tag.TagName:ToString() end) or "?"
end

function P.Run()
    local lines = {}
    local function L(fmt, ...)
        local ok, s = pcall(string.format, fmt, ...)
        lines[#lines + 1] = ok and s or tostring(fmt)
    end
    local function Section(name) L("") L("===== %s", name) end

    local pc, pawn = U.GetPC(), U.GetPawn()
    Section("player")
    L("pc: %s", pc and U.FullName(pc) or "nil")
    L("pawn: %s", pawn and U.FullName(pawn) or "nil")
    L("character key: %s", tostring(U.CharacterKey()))
    if pawn then
        local mov = U.GetMovement(pawn)
        L("movement: %s MovementSpeedMultiplier=%s MaxWalkSpeed=%s frozen=%s", mov and U.ClassName(mov) or "nil",
            tostring(U.Get(function() return mov.MovementSpeedMultiplier end)), tostring(U.Get(function() return mov.MaxWalkSpeed end)),
            tostring(U.Get(function() return mov:IsCharacterFrozen() end)))
        for _, name in ipairs({ "HydrationComponent", "SustenanceComponent", "EnduranceComponent" }) do
            local c = U.Get(function() return pawn[name] end)
            L("%s: %s cur=%s max=%s", name, U.IsValid(c) and U.ClassName(c) or "nil",
                tostring(U.Get(function() return c.CurrentHydration or c.CurrentSustenance or c.CurrentEndurance end)),
                tostring(U.Get(function() return c.CurrentMaxHydration or c.CurrentMaxSustenance or c.MaxEndurance end)))
        end
        local rest = U.Get(function() return pawn.PlayerRestComponent end)
        L("rest: %s IsResting=%s actor=%s", U.IsValid(rest) and "ok" or "nil", tostring(U.Get(function() return rest:IsResting() end)),
            tostring(U.Get(function() return rest.CurrentRestingAreaActor:GetFullName() end)))
        local det = U.Get(function() return pawn.InteractableDetector end)
        L("detector: world actor=%s interactable=%s", tostring(U.Get(function() return det.CurrentWorldActor:GetFullName() end)),
            tostring(U.Get(function() return det.CurrentInteractable:GetFullName() end)))
        local tags = {}
        pcall(function()
            pawn.GameplayEffectsComponent.GameplayTags.GameplayTags:ForEach(function(_, e) tags[#tags + 1] = TagName(e:get()) end)
        end)
        L("gameplay tags: %s", table.concat(tags, ", "))
        local spells = {}
        pcall(function()
            pc:GetSpellcastingComponent().SelectedSpells:ForEach(function(_, e) spells[#spells + 1] = U.FullName(e:get()) end)
        end)
        L("selected spells: %s", table.concat(spells, " | "))
    end

    Section("hud")
    local all = FindAllOf(Config.PATHS.UpkeepWidgetClass)
    for _, w in ipairs(all or {}) do
        L("upkeep widget: %s owner=%s", U.FullName(w), tostring(U.Get(function() return w:GetOwningPlayer():GetFullName() end)))
    end
    local widgets = HUD.Widgets()
    local upkeep = widgets.Upkeep
    if not U.IsValid(upkeep) then
        for _, w in ipairs(all or {}) do if U.IsValid(U.Get(function() return w:GetOwningPlayer() end)) then upkeep = w break end end
    end
    if U.IsValid(upkeep) then
        local tree = U.Get(function() return upkeep.WidgetTree end)
        local container = U.Get(function() return tree[Config.PATHS.UpkeepContainer] end)
        L("container: %s", U.IsValid(container) and U.FullName(container) or "nil")
        pcall(function()
            local children = container:GetAllChildren()
            children:ForEach(function(i, e) L("  child %d: %s", i, U.FullName(e:get())) end)
        end)
        local hyd = U.Get(function() return upkeep[Config.PATHS.UpkeepHydration] end)
        L("hydration radial: %s parent=%s", U.IsValid(hyd) and U.FullName(hyd) or "nil", tostring(U.Get(function() return hyd:GetParent():GetFullName() end)))
        local bar = U.Get(function() return hyd.SegmentedRadialBar end)
        if U.IsValid(bar) then
            for _, name in ipairs({ "Background", "Icon", "RadialImage", "RadialBlockedImage" }) do
                L("  %s brush resource: %s", name, tostring(U.Get(function() return bar[name].Brush.ResourceObject:GetFullName() end)))
            end
            local mid = U.Get(function() return bar.RadialImageDynamicMaterial end)
            L("  MID: %s parent=%s", U.IsValid(mid) and U.FullName(mid) or "nil", tostring(U.Get(function() return mid.Parent:GetFullName() end)))
            pcall(function()
                mid.ScalarParameterValues:ForEach(function(_, e)
                    local v = e:get()
                    L("    scalar %s = %s", U.Get(function() return v.ParameterInfo.Name:ToString() end), tostring(U.Get(function() return v.ParameterValue end)))
                end)
            end)
            pcall(function()
                mid.VectorParameterValues:ForEach(function(_, e)
                    local v = e:get()
                    local c = U.Get(function() return v.ParameterValue end)
                    L("    vector %s = (%s,%s,%s,%s)", U.Get(function() return v.ParameterInfo.Name:ToString() end),
                        tostring(c and c.R), tostring(c and c.G), tostring(c and c.B), tostring(c and c.A))
                end)
            end)
        end
        local data = U.Get(function() return hyd.RadialData end)
        if U.IsValid(data) then
            L("  RadialData: %s", U.FullName(data))
            pcall(function()
                data.SegmentedRadialStates:ForEach(function(i, e)
                    local s = e:get()
                    L("    state %d threshold=%s fill=(%.2f,%.2f,%.2f)", i, tostring(s.Threshold), s.FillColor.R, s.FillColor.G, s.FillColor.B)
                end)
            end)
        end
        L("our ring: built=%s fillParam=%s", tostring(HUD.IsBuilt()), tostring(widgets.FillParam))
    end

    Section("stool piece data")
    pcall(LoadAsset, Config.PATHS.StoolPieceData)
    local stool = StaticFindObject(Config.PATHS.StoolPieceData)
    if U.IsValid(stool) then
        L("DisplayName=%s | Description=%s", U.TextToString(U.Get(function() return stool.DisplayName end)), U.TextToString(U.Get(function() return stool.Description end)))
        L("Category=%s PieceTag=%s XP=%s Index=%s", TagName(U.Get(function() return stool.Category end)), TagName(U.Get(function() return stool.PieceTag end)),
            tostring(U.Get(function() return stool.ConstructionXPOnBuild end)), tostring(U.Get(function() return stool.BuildingPieceDataIndex end)))
        L("BuildableActor=%s", SoftPath(U.Get(function() return stool.BuildableActor end)))
        L("DisplayIcon=%s", SoftPath(U.Get(function() return stool.DisplayIcon end)))
        pcall(function()
            stool.Requirements:ForEach(function(i, e)
                local r = e:get()
                L("  req %d: %s x %s", i, tostring(U.Get(function() return r.ItemData:GetFullName() end)), tostring(U.Get(function() return r.Amount end)))
            end)
        end)
    else
        L("stool not loaded")
    end

    Section("building pieces matching toilet names")
    for _, piece in ipairs(FindAllOf("BuildingPieceData") or {}) do
        local full = U.FullName(piece)
        if U.ContainsAnyCI(full, Config.TOILET_NAME_SUBSTRINGS) then
            L("%s | DisplayName=%s | actor=%s", full, U.TextToString(U.Get(function() return piece.DisplayName end)), SoftPath(U.Get(function() return piece.BuildableActor end)))
        end
    end

    Section("summon shelter spell")
    pcall(LoadAsset, Config.PATHS.SummonShelterSpell)
    local spell = StaticFindObject(Config.PATHS.SummonShelterSpell)
    if U.IsValid(spell) then
        L("name=%s cooldown=%s cast=%s needsUnlock=%s perk=%s", U.TextToString(U.Get(function() return spell.SpellDisplayName end)),
            tostring(U.Get(function() return spell.CooldownDuration end)), tostring(U.Get(function() return spell.CastType end)),
            tostring(U.Get(function() return spell.bNeedsUnlocking end)), tostring(U.Get(function() return spell.OwningPerk:GetFullName() end)))
        L("PlacementActorClass=%s", SoftPath(U.Get(function() return spell.PlacementActorClass end)))
        L("SpellPlacementMontage=%s", tostring(U.Get(function() return spell.SpellPlacementMontage:GetFullName() end)))
        for _, mod in ipairs({ "SpellModule_Cast_0", "SpellModule_CostItems_0", "SpellModule_PlayMontage_0", "SpellModule_UtilityMagic_0" }) do
            local obj = StaticFindObject(Config.PATHS.SummonShelterSpell .. ":" .. mod)
            L("module %s: %s", mod, U.IsValid(obj) and U.ClassName(obj) or "nil")
            if U.IsValid(obj) then
                L("  UtilitySpellClass=%s", SoftPath(U.Get(function() return obj.UtilitySpellClass end)))
                pcall(function()
                    obj.ItemsCostInfo:ForEach(function(i, e)
                        local c = e:get()
                        L("  cost %d: %s x %s", i, tostring(U.Get(function() return c.ItemData:GetFullName() end)), tostring(U.Get(function() return c.Count end)))
                    end)
                end)
                L("  Montage=%s", tostring(U.Get(function() return obj.Montage:GetFullName() end)))
            end
        end
    else
        L("spell not loaded")
    end
    Section("utility spells loaded")
    for _, s in ipairs(FindAllOf("UtilitySpellData") or {}) do L("%s | %s", U.FullName(s), U.TextToString(U.Get(function() return s.SpellDisplayName end))) end

    local path = string.format("%s/probe_%s.txt", U.ModDir(), os.date("%Y%m%d_%H%M%S"))
    U.WriteFile(path, table.concat(lines, "\n") .. "\n")
    U.Log("probe written: %s (%d lines)", path, #lines)
    return path
end

return P
