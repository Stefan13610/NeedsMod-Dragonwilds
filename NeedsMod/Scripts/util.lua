-- Wspolne helpery: log, bezpieczne wywolania, timery na watku gry, gracz, pliki.
local Config = require("config")
local UEHelpers = require("UEHelpers")

local U = {}

-- ---------------------------------------------------------------- log / bezpieczenstwo
function U.Log(fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if not ok then msg = tostring(fmt) end
    print(Config.LOG_PREFIX .. " " .. msg .. "\n")
end

function U.Debug(fmt, ...)
    if Config.DEBUG then U.Log(fmt, ...) end
end

--- pcall z logiem bledu. Zwraca ok, wynik.
function U.Try(label, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then U.Log("%s failed: %s", label, tostring(result)) end
    return ok, result
end

--- Cichy pcall: wartosc albo nil.
function U.Get(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then return result end
    return nil
end

function U.IsValid(obj)
    if obj == nil then return false end
    local ok, valid = pcall(function() return obj:IsValid() end)
    return ok and valid == true
end

function U.FullName(obj)
    return U.Get(function() return obj:GetFullName() end) or "<unknown>"
end

function U.ClassName(obj)
    return U.Get(function() return obj:GetClass():GetFName():ToString() end) or ""
end

function U.TextToString(ftext)
    if ftext == nil then return "" end
    return U.Get(function() return ftext:ToString() end) or ""
end

function U.ContainsAnyCI(text, substrings)
    if not text then return false end
    local lower = string.lower(text)
    for _, s in ipairs(substrings) do
        if string.find(lower, string.lower(s), 1, true) then return true end
    end
    return false
end

--- TArray (UE4SS) -> tabela Lua (ForEach z :get(), awaryjnie indeksy). Zwykla tabela przechodzi bez zmian.
function U.ArrayToTable(arr)
    if arr == nil then return {} end
    if type(arr) == "table" then return arr end
    local out = {}
    local ok = pcall(function()
        arr:ForEach(function(_, elem)
            local v = elem
            pcall(function() v = elem:get() end)
            out[#out + 1] = v
        end)
    end)
    if ok and #out > 0 then return out end
    out = {}
    local n = U.Get(function() return #arr end) or 0
    for i = 1, n do
        local v = U.Get(function() return arr[i] end)
        if v ~= nil then out[#out + 1] = v end
    end
    return out
end

function U.Clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

-- ---------------------------------------------------------------- timery (watek gry)
-- UE4SS 4.0.0: LoopInGameThreadWithDelay / ExecuteInGameThreadWithDelay wykonuja callback na watku gry.
-- Starsze UE4SS: fallback = LoopAsync + ExecuteInGameThread (jak scheduler z wersji Palworld).
local HasNativeTimers = type(LoopInGameThreadWithDelay) == "function" and type(ExecuteInGameThreadWithDelay) == "function"
    and type(CancelDelayedAction) == "function"

local Handle = {}
Handle.__index = Handle
function Handle:Cancel()
    if self.Cancelled then return end
    self.Cancelled = true
    if self.Native ~= nil then pcall(CancelDelayedAction, self.Native) end
end
function Handle:IsActive() return not self.Cancelled end

local Tasks, NextTaskId = {}, 1
local function Now() return os.clock() end

local function FallbackSchedule(seconds, fn, repeating)
    local task = setmetatable({ Id = NextTaskId, Fn = fn, Interval = seconds, Due = Now() + seconds, Repeating = repeating, Cancelled = false }, Handle)
    NextTaskId = NextTaskId + 1
    Tasks[task.Id] = task
    return task
end

local function FallbackTick()
    local now, due = Now(), {}
    for _, task in pairs(Tasks) do if task.Due <= now then due[#due + 1] = task end end
    for _, task in ipairs(due) do
        if not task.Cancelled then
            local ok, stop = pcall(task.Fn)
            if not ok then U.Log("timer error: %s", tostring(stop)) end
            if task.Repeating and stop ~= true and not task.Cancelled then task.Due = now + task.Interval
            else task.Cancelled = true; Tasks[task.Id] = nil end
        else
            Tasks[task.Id] = nil
        end
    end
end

-- Pomiar kosztu petli moda (ile ms czasu gry zjadaja nasze timery) - dowod, ze lagi nie sa od moda.
local Perf = { Since = os.clock(), Total = 0, Calls = 0, Max = 0, MaxLabel = "" }
local function TimedCall(label, fn)
    local t0 = os.clock()
    local ok, stop = pcall(fn)
    local dt = os.clock() - t0
    Perf.Total = Perf.Total + dt
    Perf.Calls = Perf.Calls + 1
    if dt > Perf.Max then Perf.Max = dt; Perf.MaxLabel = label end
    return ok, stop
end

--- Raport kosztu od ostatniego resetu: "avg X ms/s, max Y ms (plik:linia)".
function U.PerfReport(reset)
    local window = math.max(0.001, os.clock() - Perf.Since)
    local text = string.format("mod: %.2f ms/s czasu gry, %d wywolan, max %.1f ms (%s)",
        Perf.Total * 1000 / window, Perf.Calls, Perf.Max * 1000, Perf.MaxLabel)
    if reset then Perf.Since = os.clock(); Perf.Total = 0; Perf.Calls = 0; Perf.Max = 0; Perf.MaxLabel = "" end
    return text
end

local function LabelOf(fn)
    local ok, info = pcall(debug.getinfo, fn, "S")
    if ok and info then return string.format("%s:%d", tostring(info.short_src):match("[^/\\]+$") or "?", info.linedefined or 0) end
    return "?"
end

--- Co `seconds` na watku gry, az fn zwroci true albo Cancel().
function U.Every(seconds, fn)
    if not HasNativeTimers then return FallbackSchedule(seconds, fn, true) end
    local handle = setmetatable({ Cancelled = false }, Handle)
    local label = LabelOf(fn)
    handle.Native = LoopInGameThreadWithDelay(math.max(1, math.floor(seconds * 1000)), function()
        if handle.Cancelled then return end
        local ok, stop = TimedCall(label, fn)
        if not ok then U.Log("timer error: %s", tostring(stop)) end
        if stop == true then handle:Cancel() end
    end)
    return handle
end

--- Raz po `seconds` na watku gry.
function U.Delay(seconds, fn)
    if not HasNativeTimers then return FallbackSchedule(seconds, fn, false) end
    local handle = setmetatable({ Cancelled = false }, Handle)
    handle.Native = ExecuteInGameThreadWithDelay(math.max(1, math.floor(seconds * 1000)), function()
        if handle.Cancelled then return end
        handle.Cancelled = true
        local ok, err = pcall(fn)
        if not ok then U.Log("delayed error: %s", tostring(err)) end
    end)
    return handle
end

function U.StartScheduler()
    if HasNativeTimers then
        U.Log("timers: native game-thread delayed actions")
        return
    end
    U.Log("timers: fallback scheduler (LoopAsync + ExecuteInGameThread)")
    LoopAsync(50, function()
        ExecuteInGameThread(FallbackTick)
        return false
    end)
end

--- Keybind -> watek gry.
function U.OnGameThread(label, fn)
    return function()
        ExecuteInGameThread(function() U.Try(label, fn) end)
    end
end

-- ---------------------------------------------------------------- obiekty silnika
local CDOCache = {}
function U.CDO(path)
    local obj = CDOCache[path]
    if U.IsValid(obj) then return obj end
    obj = StaticFindObject(path)
    if not U.IsValid(obj) then return nil end
    CDOCache[path] = obj
    return obj
end

function U.KismetRendering() return U.CDO(Config.PATHS.KismetRendering) end
function U.KismetMaterial()  return U.CDO(Config.PATHS.KismetMaterial) end

local NameCounter = 0
--- Unikalna FName dla StaticConstructObject (zajeta nazwa w outerze = brak obiektu).
function U.UniqueName(prefix)
    NameCounter = NameCounter + 1
    return FName(string.format("NM_%s_%d_%d", prefix, os.time() % 100000, NameCounter))
end

function U.Construct(classPath, outer, prefix)
    local class = StaticFindObject(classPath)
    if not U.IsValid(class) then U.Log("class not found: %s", classPath) return nil end
    local obj = StaticConstructObject(class, outer, U.UniqueName(prefix or "Obj"))
    if not U.IsValid(obj) then U.Log("construct failed: %s", classPath) return nil end
    return obj
end

-- ---------------------------------------------------------------- gracz
function U.GetPC()
    local ok, pc = pcall(UEHelpers.GetPlayerController)
    if not ok or not U.IsValid(pc) then return nil end
    return pc
end

function U.GetPawn()
    local pc = U.GetPC()
    if not pc then return nil end
    local pawn = U.Get(function() return pc.Pawn end)
    if not U.IsValid(pawn) then return nil end
    return pawn
end

--- Jestesmy w swiecie z postacia (nie na ekranie tytulowym): pawn z komponentem nawodnienia.
function U.InWorld()
    local pawn = U.GetPawn()
    if not pawn then return false, nil end
    local hyd = U.Get(function() return pawn.HydrationComponent end)
    if not U.IsValid(hyd) then return false, nil end
    return true, pawn
end

function U.IsDead(pawn)
    local dead = U.Get(function() return pawn.HealthComponent:IsDead() end)
    return dead == true
end

function U.GetMovement(pawn)
    local comp = U.Get(function() return pawn:GetDominionMovementComponent() end)
    if U.IsValid(comp) then return comp end
    comp = U.Get(function() return pawn.CharacterMovement end)
    if U.IsValid(comp) then return comp end
    return nil
end

function U.GuidToString(guid)
    if not guid then return nil end
    local a, b, c, d = U.Get(function() return guid.A end), U.Get(function() return guid.B end),
        U.Get(function() return guid.C end), U.Get(function() return guid.D end)
    if a == nil or b == nil then return nil end
    return string.format("%08X%08X%08X%08X", a & 0xFFFFFFFF, b & 0xFFFFFFFF, (c or 0) & 0xFFFFFFFF, (d or 0) & 0xFFFFFFFF)
end

--- Klucz postaci do pliku zapisu (GUID postaci albo "default").
function U.CharacterKey()
    local pc = U.GetPC()
    if not pc then return nil end
    local key = U.Get(function() return U.GuidToString(pc:GetCharacterGuid().InnerGuid) end)
    if key and key ~= "00000000000000000000000000000000" then return key end
    return "default"
end

-- ---------------------------------------------------------------- pliki
local ModDir = nil
function U.ModDir()
    if ModDir then return ModDir end
    local src = debug.getinfo(1, "S").source or ""
    src = src:gsub("^@", "")
    local dir = src:match("^(.*)[/\\]Scripts[/\\][^/\\]+$")
    if dir then ModDir = dir else ModDir = "." end
    return ModDir
end

function U.ReadFile(path)
    local f = io.open(path, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

function U.WriteFile(path, data)
    local f, err = io.open(path, "wb")
    if not f then U.Log("cannot write %s: %s", path, tostring(err)) return false end
    f:write(data)
    f:close()
    return true
end

-- UWAGA: nigdy os.execute / io.popen - kazde uruchomienie cmd.exe z watku gry to migajace okno konsoli
-- i kilkusekundowe zamrozenie gry (tak wygladaly "lagi" 2026-12-13). Katalog Saved/ tworzy deploy.ps1/instalator;
-- gdy go nie ma, zapis idzie do pliku plaskiego w katalogu moda (patrz state.lua).

--- Plik klucz=wartosc -> tabela stringow.
function U.ReadKV(path)
    local data, out = U.ReadFile(path), {}
    if not data then return out end
    for line in data:gmatch("[^\r\n]+") do
        local k, v = line:match("^%s*([^=#;][^=]-)%s*=%s*(.-)%s*$")
        if k then out[k] = v end
    end
    return out
end

function U.WriteKV(path, tbl)
    local keys = {}
    for k in pairs(tbl) do keys[#keys + 1] = k end
    table.sort(keys)
    local lines = {}
    for _, k in ipairs(keys) do lines[#lines + 1] = k .. "=" .. tostring(tbl[k]) end
    return U.WriteFile(path, table.concat(lines, "\n") .. "\n")
end

return U
