-- Ustawienia globalne (settings.txt) i stan per postac (Saved/<guid>.txt): licznik, oznaczone toalety.
local Config = require("config")
local U = require("util")

local S = {}

S.Settings = {}
for k, v in pairs(Config.SETTINGS_DEFAULT) do S.Settings[k] = v end

S.Character = nil         -- klucz aktualnej postaci
S.Save = { Value = 0, Marks = {} }

local function SettingsPath() return U.ModDir() .. "/settings.txt" end
-- Sciezki stanu postaci: najpierw Saved/<guid>.txt, awaryjnie <guid>.save.txt w katalogu moda (gdy brak Saved/).
local function SavePaths(key)
    return { U.ModDir() .. "/Saved/" .. key .. ".txt", U.ModDir() .. "/" .. key .. ".save.txt" }
end
local function SavePathFor(key)
    for _, p in ipairs(SavePaths(key)) do
        local f = io.open(p, "rb")
        if f then f:close() return p end
    end
    return nil
end

local function ToBool(v, default)
    if v == nil then return default end
    v = tostring(v):lower()
    if v == "true" or v == "1" or v == "yes" then return true end
    if v == "false" or v == "0" or v == "no" then return false end
    return default
end

function S.LoadSettings()
    local kv = U.ReadKV(SettingsPath())
    for k, default in pairs(Config.SETTINGS_DEFAULT) do
        if type(default) == "boolean" then S.Settings[k] = ToBool(kv[k], default)
        elseif type(default) == "number" then S.Settings[k] = tonumber(kv[k]) or default
        else S.Settings[k] = kv[k] or default end
    end
    S.Settings.RateIndex = U.Clamp(math.floor(S.Settings.RateIndex), 1, #Config.RATE_STEPS)
end

function S.SaveSettings()
    U.WriteKV(SettingsPath(), S.Settings)
end

function S.Rate() return Config.RATE_STEPS[S.Settings.RateIndex] or 1.0 end

--- Zaladuj stan postaci (raz po wejsciu do swiata). Zwraca true, gdy postac sie zmienila.
function S.LoadCharacter()
    local key = U.CharacterKey()
    if not key or key == S.Character then return false end
    S.Character = key
    local kv = U.ReadKV(SavePathFor(key) or SavePaths(key)[1])
    S.Save = { Value = tonumber(kv.Value) or 0, Marks = {} }
    for guid in (kv.Marks or ""):gmatch("[^,]+") do S.Save.Marks[guid] = true end
    U.Log("character %s loaded: meter %.1f, %d marked toilet(s)", key, S.Save.Value, S.MarkCount())
    return true
end

function S.MarkCount()
    local n = 0
    for _ in pairs(S.Save.Marks) do n = n + 1 end
    return n
end

local LastWrite = 0
--- Zapis stanu postaci; `force` omija throttling (10 s).
function S.SaveCharacter(force)
    if not S.Character then return end
    local now = os.clock()
    if not force and now - LastWrite < 10 then return end
    LastWrite = now
    local marks = {}
    for guid in pairs(S.Save.Marks) do marks[#marks + 1] = guid end
    table.sort(marks)
    local data = {
        Value = string.format("%.2f", S.Save.Value),
        Marks = table.concat(marks, ","),
    }
    local paths = SavePaths(S.Character)
    local target = SavePathFor(S.Character)
    if not target then
        -- Saved/ istnieje? (bez mkdir - zadnych polecen systemowych z watku gry); inaczej plik plaski obok skryptow
        local f = io.open(paths[1], "wb")
        if f then f:close() target = paths[1] else target = paths[2] end
    end
    U.WriteKV(target, data)
end

--- Opuszczenie swiata: zapisz i zapomnij postac (nastepne wejscie laduje od nowa).
function S.LeaveWorld()
    if not S.Character then return end
    S.SaveCharacter(true)
    S.Character = nil
end

return S
