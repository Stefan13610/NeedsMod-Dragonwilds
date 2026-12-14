-- Czwarty pierscien w HUD obok nawodnienia / sytosci / odpoczynku + pasek komunikatow + panel ustawien.
-- Budowa z /Script/UMG.* przez StaticConstructObject, wpiety do HorizontalBox_1 widgetu WBP_SurvivalCore_Upkeep_C.
-- Pierscien = Image z wlasnym MID z materialu pierscienia gry (parametr wypelnienia wykrywany), fallback = ProgressBar.
local Config = require("config")
local U = require("util")
local State = require("state")

local H = {}

local W = {}            -- uchwyty widgetow (porzucane w calosci przy przebudowie)
local Built = false
local LastAttempt = -100
local Pulse = false
local MsgTimer = nil
local PanelText = nil
local LastValue = 0

local VIS_VISIBLE, VIS_COLLAPSED, VIS_SELFHIT = 0, 1, 4
local ALIGN_FILL, ALIGN_CENTER = 0, 2

local function Color(value)
    local stops = Config.HUD_COLORS
    local lo, hi = stops[1], stops[#stops]
    for i = 1, #stops - 1 do
        if value >= stops[i][1] and value <= stops[i + 1][1] then lo, hi = stops[i], stops[i + 1] break end
    end
    local span = hi[1] - lo[1]
    local t = span > 0 and U.Clamp((value - lo[1]) / span, 0, 1) or 0
    local c = {}
    for i = 1, 3 do c[i] = lo[2][i] + (hi[2][i] - lo[2][i]) * t end
    return { R = c[1], G = c[2], B = c[3], A = 1.0 }
end

local function FindUpkeep()
    local all = FindAllOf(Config.PATHS.UpkeepWidgetClass)
    if not all then return nil end
    for _, w in ipairs(all) do
        local hyd = U.Get(function() return w[Config.PATHS.UpkeepHydration] end)
        local owner = U.Get(function() return w:GetOwningPlayer() end)
        if U.IsValid(hyd) and U.IsValid(owner) then return w end
    end
    return nil
end

local function ResourceOf(image)
    return U.Get(function() return image.Brush.ResourceObject end)
end

local function SetBrushFromObject(image, obj)
    if not U.IsValid(obj) then return false end
    local cls = U.ClassName(obj)
    if cls:find("Texture") then return pcall(function() image:SetBrushFromTexture(obj, false) end) end
    return pcall(function() image:SetBrushFromMaterial(obj) end)
end

--- Lista parametrow skalarnych MID: name -> value.
local function ScalarParams(mid)
    local out = {}
    pcall(function()
        mid.ScalarParameterValues:ForEach(function(_, elem)
            local v = elem:get()
            local name = U.Get(function() return v.ParameterInfo.Name:ToString() end)
            local value = U.Get(function() return v.ParameterValue end)
            if name then out[name] = value end
        end)
    end)
    return out
end

local function CopyParams(src, dst)
    pcall(function()
        src.ScalarParameterValues:ForEach(function(_, elem)
            local v = elem:get()
            local name = v.ParameterInfo.Name
            local value = v.ParameterValue
            pcall(function() dst:SetScalarParameterValue(name, value) end)
        end)
    end)
    pcall(function()
        src.VectorParameterValues:ForEach(function(_, elem)
            local v = elem:get()
            pcall(function() dst:SetVectorParameterValue(v.ParameterInfo.Name, v.ParameterValue) end)
        end)
    end)
    pcall(function()
        src.TextureParameterValues:ForEach(function(_, elem)
            local v = elem:get()
            pcall(function() dst:SetTextureParameterValue(v.ParameterInfo.Name, v.ParameterValue) end)
        end)
    end)
end

local function DetectFillParam(params, hint)
    if Config.HUD_FILL_PARAM_OVERRIDE then return Config.HUD_FILL_PARAM_OVERRIDE end
    for _, name in ipairs(Config.HUD_FILL_PARAM_CANDIDATES) do
        for pname in pairs(params) do
            if pname:lower() == name:lower() then return pname end
        end
    end
    local best, bestDist = nil, 10
    for pname, value in pairs(params) do
        if type(value) == "number" and value >= 0 and value <= 1 and hint then
            local d = math.abs(value - hint)
            if d < bestDist then best, bestDist = pname, d end
        end
    end
    return best
end

local function BuildRing(tree, upkeep, hydration, overlay)
    local srcBar = U.Get(function() return hydration.SegmentedRadialBar end)
    if not U.IsValid(srcBar) then U.Log("hud: SegmentedRadialBar not found") return false end

    -- tlo
    local bg = U.Construct(Config.PATHS.UMG.Image, tree, "Bg")
    if bg then
        if not SetBrushFromObject(bg, ResourceOf(U.Get(function() return srcBar.Background end))) then
            pcall(function() bg:SetVisibility(VIS_COLLAPSED) end)
        end
        pcall(function() bg:SetVisibility(VIS_SELFHIT) end)
        overlay:AddChildToOverlay(bg)
        pcall(function() bg.Slot:SetHorizontalAlignment(ALIGN_FILL) bg.Slot:SetVerticalAlignment(ALIGN_FILL) end)
        W.Bg = bg
    end

    -- wypelnienie: wlasny MID z materialu gry
    local srcMid = U.Get(function() return srcBar.RadialImageDynamicMaterial end)
    local parent = U.IsValid(srcMid) and U.Get(function() return srcMid.Parent end) or nil
    if not U.IsValid(parent) then parent = ResourceOf(U.Get(function() return srcBar.RadialImage end)) end
    local mid = nil
    if U.IsValid(parent) and U.KismetMaterial() then
        mid = U.Get(function() return U.KismetMaterial():CreateDynamicMaterialInstance(upkeep, parent, U.UniqueName("Mid"), 0) end)
    end
    if U.IsValid(mid) then
        if U.IsValid(srcMid) then CopyParams(srcMid, mid) end
        local params = ScalarParams(U.IsValid(srcMid) and srcMid or mid)
        local names = {}
        for k, v in pairs(params) do names[#names + 1] = string.format("%s=%s", k, tostring(v)) end
        local hydRatio = U.Get(function()
            local pawn = U.GetPawn()
            return pawn.HydrationComponent.CurrentHydration / pawn.HydrationComponent.CurrentMaxHydration
        end)
        W.FillParam = DetectFillParam(params, hydRatio)
        U.Log("hud: ring material %s, scalar params [%s], fill param -> %s", U.ClassName(parent), table.concat(names, ", "), tostring(W.FillParam))
        if W.FillParam then
            local fill = U.Construct(Config.PATHS.UMG.Image, tree, "Fill")
            if fill and pcall(function() fill:SetBrushFromMaterial(mid) end) then
                pcall(function() fill:SetVisibility(VIS_SELFHIT) end)
                overlay:AddChildToOverlay(fill)
                pcall(function() fill.Slot:SetHorizontalAlignment(ALIGN_FILL) fill.Slot:SetVerticalAlignment(ALIGN_FILL) end)
                W.Fill, W.Mid = fill, mid
            end
        end
    else
        U.Log("hud: no ring material (parent valid=%s), using progress bar", tostring(U.IsValid(parent)))
    end

    if not W.Fill then
        local bar = U.Construct(Config.PATHS.UMG.ProgressBar, tree, "Bar")
        if not bar then return false end
        pcall(function() bar.BarFillType = 3 end) -- BottomToTop
        pcall(function() bar:SetVisibility(VIS_SELFHIT) end)
        overlay:AddChildToOverlay(bar)
        pcall(function() bar.Slot:SetHorizontalAlignment(ALIGN_FILL) bar.Slot:SetVerticalAlignment(ALIGN_FILL) end)
        W.Bar = bar
    end

    -- ikona
    local iconBox = U.Construct(Config.PATHS.UMG.SizeBox, tree, "IconBox")
    local icon = U.Construct(Config.PATHS.UMG.Image, tree, "Icon")
    if iconBox and icon then
        local size = math.floor(Config.HUD_RING_SIZE * 0.42)
        pcall(function() iconBox:SetWidthOverride(size) iconBox:SetHeightOverride(size) end)
        local path = U.ModDir() .. "/" .. Config.HUD_ICON_FILE
        local tex = U.KismetRendering() and U.Get(function() return U.KismetRendering():ImportFileAsTexture2D(upkeep, path) end) or nil
        if U.IsValid(tex) then
            pcall(function() icon:SetBrushFromTexture(tex, false) end)
            W.IconTexture = tex
        else
            U.Log("hud: icon import failed (%s), using hydration icon", path)
            SetBrushFromObject(icon, ResourceOf(U.Get(function() return srcBar.Icon end)))
        end
        pcall(function() icon:SetVisibility(VIS_SELFHIT) end)
        iconBox:AddChild(icon)
        overlay:AddChildToOverlay(iconBox)
        pcall(function() iconBox.Slot:SetHorizontalAlignment(ALIGN_CENTER) iconBox.Slot:SetVerticalAlignment(ALIGN_CENTER) end)
        W.Icon = icon
    end
    return true
end

local function MakeText(tree, hydration, prefix, size)
    local text = U.Construct(Config.PATHS.UMG.TextBlock, tree, prefix)
    if not text then return nil end
    local srcText = U.Get(function() return hydration.CurrentValueText end)
    if U.IsValid(srcText) then
        pcall(function() text:SetFont(srcText.Font) end)
    end
    pcall(function() text:SetJustification(1) end) -- Center
    pcall(function() text:SetVisibility(VIS_SELFHIT) end)
    pcall(function() text:SetAutoWrapText(true) end)
    return text
end

local function Build()
    local upkeep = FindUpkeep()
    if not upkeep then return false end
    local tree = U.Get(function() return upkeep.WidgetTree end)
    local hydration = U.Get(function() return upkeep[Config.PATHS.UpkeepHydration] end)
    if not U.IsValid(tree) or not U.IsValid(hydration) then return false end
    local container = U.Get(function() return tree[Config.PATHS.UpkeepContainer] end)
    if not U.IsValid(container) then container = U.Get(function() return hydration.Slot.Parent end) end
    if not U.IsValid(container) then U.Log("hud: ring container not found") return false end

    local root = U.Construct(Config.PATHS.UMG.VerticalBox, tree, "Root")
    local sizeBox = U.Construct(Config.PATHS.UMG.SizeBox, tree, "Size")
    local overlay = U.Construct(Config.PATHS.UMG.Overlay, tree, "Overlay")
    if not (root and sizeBox and overlay) then return false end
    pcall(function() sizeBox:SetWidthOverride(Config.HUD_RING_SIZE) sizeBox:SetHeightOverride(Config.HUD_RING_SIZE) end)

    if not BuildRing(tree, upkeep, hydration, overlay) then return false end
    sizeBox:AddChild(overlay)
    root:AddChildToVerticalBox(sizeBox)
    pcall(function() sizeBox.Slot:SetHorizontalAlignment(ALIGN_CENTER) end)

    W.Value = MakeText(tree, hydration, "Value")
    if W.Value then
        root:AddChildToVerticalBox(W.Value)
        pcall(function() W.Value.Slot:SetHorizontalAlignment(ALIGN_CENTER) end)
    end
    W.Msg = MakeText(tree, hydration, "Msg")
    if W.Msg then
        local msgBox = U.Construct(Config.PATHS.UMG.SizeBox, tree, "MsgBox")
        if msgBox then
            pcall(function() msgBox:SetWidthOverride(260) end)
            msgBox:AddChild(W.Msg)
            root:AddChildToVerticalBox(msgBox)
            pcall(function() msgBox.Slot:SetHorizontalAlignment(ALIGN_CENTER) end)
        else
            root:AddChildToVerticalBox(W.Msg)
        end
        pcall(function() W.Msg:SetVisibility(VIS_COLLAPSED) end)
    end

    pcall(function() root:SetVisibility(VIS_SELFHIT) end)
    local added = pcall(function() container:AddChild(root) end)
    if not added then
        added = pcall(function() container:AddChildToHorizontalBox(root) end)
    end
    if not added then U.Log("hud: AddChild failed on %s", U.ClassName(container)) return false end
    pcall(function() root.Slot:SetPadding({ Left = 10.0, Top = 0.0, Right = 0.0, Bottom = 0.0 }) end)
    pcall(function() root.Slot:SetVerticalAlignment(1) end) -- Top, jak pozostale pierscienie

    W.Root, W.Upkeep, W.Container = root, upkeep, container
    Built = true
    U.Log("hud: ring built in %s (%s)", U.ClassName(container), W.Mid and "material" or "progress bar")
    return true
end

--- Porzuc wszystkie uchwyty (po przebudowie HUD przez gre). Nie dotyka starych obiektow.
function H.Drop(reason)
    if Built then U.Log("hud: dropped (%s)", reason or "?") end
    W = {}
    Built = false
    LastAttempt = os.clock()
end

local function Alive()
    if not Built then return false end
    if not U.IsValid(W.Root) or not U.IsValid(W.Upkeep) then return false end
    local parent = U.Get(function() return W.Root:GetParent() end)
    if not U.IsValid(parent) then return false end
    return true
end

function H.ShowMessage(text)
    if not Alive() or not W.Msg then return end
    if MsgTimer then MsgTimer:Cancel() MsgTimer = nil end
    pcall(function() W.Msg:SetText(FText(text)) W.Msg:SetVisibility(VIS_SELFHIT) end)
    MsgTimer = U.Delay(Config.HUD_MESSAGE_SECONDS, function()
        MsgTimer = nil
        if PanelText then H.SetPanel(PanelText) return end
        if U.IsValid(W.Msg) then pcall(function() W.Msg:SetVisibility(VIS_COLLAPSED) end) end
    end)
end

--- Panel ustawien = staly tekst w pasku komunikatow (nil = schowaj).
function H.SetPanel(text)
    PanelText = text
    if not Alive() or not W.Msg then return end
    if MsgTimer then MsgTimer:Cancel() MsgTimer = nil end
    if text then
        pcall(function() W.Msg:SetText(FText(text)) W.Msg:SetVisibility(VIS_SELFHIT) end)
    else
        pcall(function() W.Msg:SetVisibility(VIS_COLLAPSED) end)
    end
end

function H.Update(value)
    LastValue = value or LastValue
    local inWorld = U.InWorld()
    if not inWorld then
        if Built then H.Drop("left world") end
        return
    end
    if not Alive() then
        if Built then H.Drop("widget gone") end
        if os.clock() - LastAttempt < Config.HUD_REBUILD_RETRY_SECONDS then return end
        LastAttempt = os.clock()
        local ok, built = U.Try("hud build", Build)
        if not (ok and built) then return end
        if PanelText then H.SetPanel(PanelText) end
    end
    local show = State.Settings.Enabled and State.Settings.ShowRing
    pcall(function() W.Root:SetVisibility(show and VIS_SELFHIT or VIS_COLLAPSED) end)
    if not show then return end

    local v = LastValue
    local ratio = U.Clamp(v / Config.METER_MAX, 0, 1)
    if Config.HUD_FILL_REVERSED then ratio = 1 - ratio end
    local color = Color(v)
    if W.Mid and W.FillParam then
        pcall(function() W.Mid:SetScalarParameterValue(FName(W.FillParam), ratio) end)
        pcall(function() W.Fill:SetColorAndOpacity(color) end)
    elseif W.Bar then
        pcall(function() W.Bar:SetPercent(ratio) W.Bar:SetFillColorAndOpacity(color) end)
    end
    if W.Icon then pcall(function() W.Icon:SetColorAndOpacity(color) end) end
    if W.Value then pcall(function() W.Value:SetText(FText(string.format("%d/%d", math.floor(v + 0.5), Config.METER_MAX))) end) end
    if v >= Config.HUD_PULSE_FROM then
        Pulse = not Pulse
        pcall(function() W.Root:SetRenderOpacity(Pulse and 1.0 or 0.45) end)
    else
        if Pulse then Pulse = false end
        pcall(function() W.Root:SetRenderOpacity(1.0) end)
    end
end

function H.Install()
    U.Try("hook ClientRestart", function()
        RegisterHook(Config.PATHS.ClientRestart, function()
            H.Drop("ClientRestart")
        end)
    end)
    U.Every(Config.HUD_REFRESH_SECONDS, function()
        U.Try("hud refresh", function() H.Update(nil) end)
        return false
    end)
end

function H.IsBuilt() return Alive() end
function H.Widgets() return W end

return H
