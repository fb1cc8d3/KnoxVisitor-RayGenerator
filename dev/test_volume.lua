-- Banc hors jeu de RGEN_Volume.lua (0.2.9) : les sons du mod suivent le réglage « Volume des sons » du jeu.
-- Usage : lua dev/test_volume.lua   (depuis la racine du dépôt)
local MEDIA = "mod/Contents/mods/RayGenerator/42/media/"
local function read(path) local f = assert(io.open(path, "rb"), path) local s = f:read("a") f:close() return s end
local function list(t) return { size = function() return #t end, get = function(_, i) return t[i + 1] end } end

-- les vrais noms des sons du mod, et deux sons qui ne sont pas à lui
local names, script = {}, read(MEDIA .. "scripts/RayGenerator/RGEN_Sounds.txt")
for name in script:gsub("/%*.-%*/", ""):gmatch("sound%s+([%w_]+)%s*{") do names[#names + 1] = name end
assert(#names >= 1, "aucun son lu")

local function run(source)
    local byName, sets, advanced, option, tick = {}, 0, false, 8, nil
    local function sound(name)
        local s = { v = 1 }
        function s:getName() return name end
        function s:setUserVolume(v) s.v = v sets = sets + 1 end
        byName[name] = s
        return s
    end
    local mine, others = {}, { sound("AxeSwing"), sound("XRGEN_Hit") }
    for _, n in ipairs(names) do mine[#mine + 1] = sound(n) end
    local env = setmetatable({
        GameSounds = { getCategories = function() return list({ "Item", "Object" }) end,
            getSoundsInCategory = function(c) return list(c == "Item" and mine or others) end },
        SystemDisabler = { getEnableAdvancedSoundOptions = function() return advanced end,
            setEnableAdvancedSoundOptions = function(b) advanced = b end },
        getCore = function() return { getOptionSoundVolume = function() return option end } end,
        Events = { OnTick = { Add = function(f) tick = f end } },
    }, { __index = _G })
    assert(load(source, "RGEN_Volume.lua", "t", env))()
    local function expect(v)
        for _, n in ipairs(names) do
            if math.abs(byName[n].v - v) > 1e-9 then return n .. " à " .. byName[n].v .. " au lieu de " .. v end
        end
        if byName.AxeSwing.v ~= 1 or byName["XRGEN_Hit"].v ~= 1 then return "un son qui n'est pas au mod a changé" end
    end
    tick()
    if not advanced then return "volume par son pas allumé" end
    local why = expect(0.8)
    if why then return "au départ : " .. why end
    local before = sets
    for _ = 1, 100 do tick() end
    if sets ~= before then return "réécrit sans changement" end
    option = 0; tick(); why = expect(0)
    if why then return "réglage à 0 : " .. why end
    option = 10; tick(); why = expect(1)
    if why then return "réglage à 10 : " .. why end
end

local SOURCE = read(MEDIA .. "lua/client/RayGenerator/RGEN_Volume.lua")
local why = run(SOURCE)
assert(why == nil, why)
local caught = 0
local MUTATIONS = {
    { "SystemDisabler.setEnableAdvancedSoundOptions(true)", "" },
    { "volume / 10", "volume" },
    { "if volume == last then return end", "" },
    { "    last = volume\n", "    if last then return end last = volume\n" },
    { "== PREFIX then", "~= nil then" },
}
for i, m in ipairs(MUTATIONS) do
    local a, b = SOURCE:find(m[1], 1, true)
    assert(a, "mutation " .. i .. " introuvable")
    if run(SOURCE:sub(1, a - 1) .. m[2] .. SOURCE:sub(b + 1)) then caught = caught + 1 else print("SURVIT : " .. m[1]) end
end
print(string.format("test_volume : %d sons suivent le réglage du jeu, %d mutations sur %d", #names, caught, #MUTATIONS))
os.exit(caught == #MUTATIONS and 0 or 1)
