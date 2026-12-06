-- Ray Generator : banc d'essai hors jeu (Lua 5.4 ou plus).
--
--   lua dev/test_raygen.lua               les cas, en solo, sur un serveur et chez un joueur
--   lua dev/test_raygen.lua --mutations   chaque mutation du code du mod doit faire échouer le banc
--
-- Un « jeu simulé strict » : chaque machine (solo, serveur, joueur) a son propre environnement Lua, avec
-- seulement les fonctions du jeu dont le mod se sert (vérifiées dans Umbrella et le jar 42.22.2) ; toute autre
-- variable globale lue est une erreur. Comme dans Kahlua : pas de next, pas de math.random. Le dossier server/
-- est chargé aussi chez le joueur (comme dans le jeu), le dossier client/ jamais sur le serveur.
-- L'envoi d'une action au serveur imite NetTimedAction (42.22.2) : le joueur lit les champs nommés comme les
-- paramètres de new, le serveur rappelle new avec ces valeurs puis complete (jamais isValid).

local ROOT = (arg and arg[0] or "dev/test_raygen.lua"):gsub("dev/test_raygen%.lua$", "")
if ROOT == "" then ROOT = "./" end
local MEDIA = ROOT .. "mod/Contents/mods/RayGenerator/42/media/"
local LUA = MEDIA .. "lua/"

local MUTATION = nil   -- { file, find, repl }

local function readFile(path)
    local f = assert(io.open(path, "rb"), "fichier introuvable : " .. path)
    local s = f:read("a"); f:close(); return s
end

local function source(rel)
    local s = readFile(LUA .. rel)
    if MUTATION and MUTATION[1] == rel then
        local a, b = s:find(MUTATION[2], 1, true)
        assert(a, "mutation introuvable dans " .. rel .. " : " .. MUTATION[2])
        s = s:sub(1, a - 1) .. MUTATION[3] .. s:sub(b + 1)
    end
    return s
end

-- ============================================================================ le jeu simulé
local function newMachine(mode)   -- mode : "solo" | "server" | "client"
    local G = { _log = {} }
    local env = setmetatable({}, {
        __index = function(_, k)
            local v = G[k]
            if v == nil and (k == "RayGenerator" or k == "RGEN_InsertCellsAction") then return nil end
            if v == nil then error("global inconnue lue par le mod : " .. tostring(k), 2) end
            return v
        end,
        __newindex = function(_, k, v) G[k] = v end,
    })
    G.G = G
    for _, k in ipairs({ "print", "pairs", "ipairs", "tostring", "tonumber", "type", "string", "table",
                         "setmetatable", "getmetatable", "pcall", "error", "select", "unpack", "rawget", "rawset" }) do
        G[k] = _G[k]
    end
    G.unpack = table.unpack
    G.print = function() end
    G.math = {}
    for k, v in pairs(math) do if k ~= "random" and k ~= "randomseed" then G.math[k] = v end end

    G.isClient = function() return mode == "client" end
    G.isServer = function() return mode == "server" end
    G.getDebug = function() return false end
    G.SandboxVars = { RayGenerator = {}, GeneratorFuelConsumption = 0.1 }

    -- événements
    G.events = {}
    G.Events = setmetatable({}, { __index = function(t, name)
        local e = { Add = function(fn) G.events[name] = G.events[name] or {}; table.insert(G.events[name], fn) end }
        rawset(t, name, e); return e
    end })
    G.fire = function(name, ...) for _, fn in ipairs(G.events[name] or {}) do fn(...) end end

    -- instanceof
    G.instanceof = function(o, cls) return type(o) == "table" and o._cls ~= nil and o._cls[cls] == true end

    -- objets du script (ScriptManager)
    G.scriptItems = { ["RayGenerator.RayGenerator"] = true, ["RayGenerator.RayCell"] = true,
                      ["RayGenerator.RayGeneratorMagazine"] = true }
    local sm = { FindItem = function(_, t)
        if G.scriptItems[t] then return { getDisplayName = function() return "name:" .. t end } end
        return nil
    end }
    G.getScriptManager = function() return sm end

    -- bâtiments, cases, générateurs
    G.newBuilding = function()
        local b = { toxic = false, setCalls = 0 }
        function b:isToxic() return self.toxic end
        function b:setToxic(v) self.toxic = v; self.setCalls = self.setCalls + 1 end
        return b
    end
    G.newSquare = function(x, y, z, building, outside)
        local sq = { x = x, y = y, z = z, building = building, outside = outside, special = {} }
        function sq:getX() return self.x end
        function sq:getY() return self.y end
        function sq:getZ() return self.z end
        function sq:getBuilding() return self.building end
        function sq:isOutside() return self.outside == true end
        function sq:getSpecialObjects() return G.jlist(self.special) end
        return sq
    end
    G.jlist = function(t)
        return { size = function() return #t end, get = function(_, i) return t[i + 1] end }
    end
    G.processList = {}
    G.processCalls = 0
    G.getCell = function() return { getProcessIsoObjects = function()
        G.processCalls = G.processCalls + 1; return G.jlist(G.processList) end } end

    G.newGenerator = function(itemType, sq)
        local g = { _cls = { IsoGenerator = true, IsoObject = true }, itemType = itemType, sq = sq, fuel = 0,
                    condition = 100, activated = false, md = {}, index = 1, power = 0.02, syncs = 0, items = {} }
        function g:getGeneratorItemType() return self.itemType end
        function g:getMaxFuel() return 10.0 end
        function g:getFuel() return self.fuel end
        function g:setFuel(f) self.fuel = math.max(0, math.min(10, f)); self.syncs = self.syncs + 1 end
        function g:getFuelPercentage() return self.fuel / 10 * 100 end
        function g:getCondition() return self.condition end
        function g:isActivated() return self.activated end
        function g:getSquare() return self.sq end
        function g:getModData() return self.md end
        function g:getObjectIndex() return self.index end
        function g:getTotalPowerUsing() return self.power end
        function g:getItemsPowered() return G.jlist(self.items) end
        function g:getBasePowerConsumptionString() return "0.02" end
        function g:getTotalPowerUsingString() return tostring(self.power) end
        if sq then table.insert(sq.special, g) end
        return g
    end

    -- objets d'inventaire et conteneurs
    G.newItem = function(fullType) return { fullType = fullType, getFullType = function(s) return s.fullType end } end
    G.newContainer = function(name)
        local c = { name = name, items = {}, removed = {} }
        local function match(t, it) return it.fullType == t end
        function c:add(it) table.insert(self.items, it); it.container = self; return it end
        function c:getCountType(t) local n = 0; for _, it in ipairs(self.items) do if match(t, it) then n = n + 1 end end; return n end
        function c:getFirstType(t) for _, it in ipairs(self.items) do if match(t, it) then return it end end return nil end
        function c:Remove(it)
            for i, x in ipairs(self.items) do if x == it then table.remove(self.items, i); it.container = nil; return end end
        end
        function c:bags() return self.subs or {} end
        function c:getCountTypeRecurse(t)
            local n = self:getCountType(t)
            for _, b in ipairs(self:bags()) do n = n + b:getCountType(t) end
            return n
        end
        function c:getAllTypeRecurse(t)
            local out = {}
            for _, it in ipairs(self.items) do if match(t, it) then table.insert(out, it) end end
            for _, b in ipairs(self:bags()) do for _, it in ipairs(b.items) do if match(t, it) then table.insert(out, it) end end end
            return G.jlist(out)
        end
        return c
    end
    G.sent = {}
    G.sendRemoveItemFromContainer = function(c, it) table.insert(G.sent, { c = c, it = it }) end

    G.newPlayer = function()
        local p = { inv = G.newContainer("main") }
        function p:getInventory() return self.inv end
        function p:removeFromHands() end
        function p:faceThisObject() end
        function p:shouldBeTurning() return false end
        function p:setMetabolicTarget() end
        function p:SetVariable() end
        function p:reportEvent() end
        function p:playSound() return 7 end
        function p:stopOrTriggerSound() end
        function p:isTimedActionInstant() return false end
        return p
    end
    G.Metabolics = { LightDomestic = 1 }

    -- actions (ISBaseTimedAction minimal)
    G.ISBaseTimedAction = {}
    function G.ISBaseTimedAction:derive(name)
        local cls = setmetatable({ Type = name }, { __index = self }); cls.__index = cls; return cls
    end
    function G.ISBaseTimedAction.new(cls, character)
        local o = setmetatable({}, cls); o.character = character; return o
    end
    function G.ISBaseTimedAction:setActionAnim() end
    function G.ISBaseTimedAction.stop() end
    function G.ISBaseTimedAction.perform() end
    G.ISAddFuel = G.ISBaseTimedAction:derive("ISAddFuel")
    function G.ISAddFuel:isValid() G._log.vanillaAddFuelValid = true; return true end
    function G.ISAddFuel:complete() G._log.vanillaAddFuelComplete = true; return true end

    -- butin
    G.ProceduralDistributions = { list = {} }
    for _, n in ipairs({ "CrateGenerator", "ElectricianTools", "ToolStoreBooks", "MagazineRackMixed",
                         "ArmyStorageElectronics", "RadioFactoryComponents" }) do
        G.ProceduralDistributions.list[n] = { items = { "Base.Vanilla", 5 } }
    end
    G.parses = 0
    G.ItemPickerJava = { Parse = function() G.parses = G.parses + 1 end }

    -- client
    if mode ~= "server" then
        G.getText = function(key, ...)
            local a = { ... }
            local s = key
            for i = 1, #a do s = s .. "|" .. tostring(a[i]) end
            return s
        end
        G.getTexture = function(n) return "tex:" .. n end
        G.queue = {}
        G.transfers = {}
        G.ISTimedActionQueue = { add = function(a) table.insert(G.queue, a) end }
        G.ISInventoryPaneContextMenu = { transferIfNeeded = function(p, it)
            table.insert(G.transfers, it)
            if it.container ~= p.inv then it.container:Remove(it); p.inv:add(it) end
        end }
        G.luautils = { walkAdj = function() return true end }
        local function newMenu()
            local m = { options = {}, subs = {} }
            function m:addOption(name, target, fn, ...)
                local o = { name = name, target = target, onSelect = fn, params = { ... } }
                table.insert(self.options, o); return o
            end
            m.addGetUpOption = m.addOption
            function m:getOptionFromName(n) for _, o in ipairs(self.options) do if o.name == n then return o end end end
            function m:addSubMenu(o, sub) o.subOption = #self.subs + 1; self.subs[o.subOption] = sub end
            function m:getSubMenu(i) return self.subs[i] end
            return m
        end
        G.newMenu = newMenu
        G.ISContextMenu = { getNew = function() return newMenu() end }
        G.ISWorldObjectContextMenu = { fetchVars = {} }
        G.ISWorldObjectContextMenu.addToolTip = function()
            local t = { description = "" }
            function t:setName(n) self.name = n end
            return t
        end
        G.ISWorldObjectContextMenu.onAddFuelGenerator = function() G._log.vanillaOnAddFuel = true end
        G.ISWorldObjectContextMenu.doAddFuelGenerator = function() G._log.vanillaDoAddFuel = true end
        G.ISGeneratorInfoWindow = {}
        G.ISGeneratorInfoWindow.getRichText = function() G._log.vanillaRichText = true; return "vanilla" end
        G.ISGeneratorInfoWindow.setObject = function(self, o) self.object = o end
        G.players = {}
        G.getSpecificPlayer = function(n) return G.players[n] end
    end

    -- require : nos fichiers sont chargés depuis le mod ; ceux du jeu sont déjà simulés
    local loaded = {}
    local function loadMod(rel)
        if loaded[rel] then return end
        loaded[rel] = true
        local chunk = assert(load(source(rel), "@" .. rel, "t", env))
        chunk()
    end
    G.require = function(name)
        local map = {
            ["RayGenerator/RGEN_Core"] = "shared/RayGenerator/RGEN_Core.lua",
            ["TimedActions/RayGenerator/RGEN_InsertCellsAction"] = "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua",
        }
        if map[name] then loadMod(map[name]) end
    end
    G.loadMod = loadMod
    -- ordre du jeu : shared, server, client
    loadMod("shared/RayGenerator/RGEN_Core.lua")
    loadMod("shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua")
    loadMod("server/RayGenerator/RGEN_Loot.lua")
    loadMod("server/RayGenerator/RGEN_Server.lua")
    if mode ~= "server" then loadMod("client/RayGenerator/RGEN_Client.lua") end
    return G, env
end

-- ============================================================================ outils de test
local failures = 0
local current = ""
local function check(cond, msg)
    if not cond then
        failures = failures + 1
        if not MUTATION then print("  ECHEC [" .. current .. "] " .. msg) end
    end
end
local function near(a, b) return math.abs(a - b) < 1e-6 end

local function setup(mode)
    local G = newMachine(mode)
    local b = G.newBuilding()
    local sq = G.newSquare(10, 20, 0, b, false)
    local gen = G.newGenerator("RayGenerator.RayGenerator", sq)
    local p = G.newPlayer()
    return G, gen, p, b, sq
end

local function giveCells(G, p, t, n, bag)
    local c = p.inv
    if bag then
        p.inv.subs = p.inv.subs or {}
        if not p.inv.subs[1] then p.inv.subs[1] = G.newContainer("bag") end
        c = p.inv.subs[1]
    end
    for _ = 1, n do c:add(G.newItem(t)) end
end

-- ============================================================================ les cas
local CASES = {}
local function case(name, fn) table.insert(CASES, { name = name, fn = fn }) end

case("coeur : notre générateur, cellules, place, plan", function()
    local G, gen = setup("solo")
    local RG = G.RayGenerator
    check(RG.isRayGenerator(gen), "notre générateur reconnu")
    check(not RG.isRayGenerator(G.newGenerator("Base.Generator", nil)), "générateur du jeu pas reconnu")
    check(not RG.isRayGenerator({ getGeneratorItemType = function() return RG.ITEM end }), "objet non IsoGenerator refusé")
    check(not RG.isRayGenerator(nil), "nil refusé")
    check(RG.cellsPerTank() == 20, "20 cellules par défaut")
    check(near(RG.cellFuel(gen), 0.5), "une cellule = 0,5")
    G.SandboxVars.RayGenerator.CellsPerTank = 2
    check(RG.cellsPerTank() == 5, "option bornée à 5")
    G.SandboxVars.RayGenerator.CellsPerTank = 500
    check(RG.cellsPerTank() == 100, "option bornée à 100")
    G.SandboxVars.RayGenerator.CellsPerTank = nil
    check(RG.cellsThatFit(gen) == 20, "vide : 20 cellules")
    gen.fuel = 9.5
    check(RG.cellsThatFit(gen) == 1, "9,5 : 1 cellule")
    gen.fuel = 9.8
    check(RG.cellsThatFit(gen) == 0, "9,8 : plus de place")
    gen.fuel = 10
    check(RG.cellsThatFit(gen) == 0, "plein : 0")
    gen.fuel = 6.25
    check(near(RG.cellsInside(gen), 12.5), "6,25 = 12,5 cellules")
    -- types acceptés
    check(#RG.cellTypes() == 1 and RG.cellTypes()[1] == RG.CELL, "sans Retro Ray Gun : nos cellules seules")
    G.scriptItems["RetroRayGun.EnergyCell"] = true
    check(#RG.cellTypes() == 2 and RG.cellTypes()[2] == RG.RRG_CELL, "avec Retro Ray Gun : ses cellules aussi")
    G.SandboxVars.RayGenerator.RayGunCells = false
    check(#RG.cellTypes() == 1, "option RayGunCells coupée")
    G.SandboxVars.RayGenerator.RayGunCells = nil
    G.scriptItems["PlasmaSaber.SaberCell"] = true
    check(not RG.isCellType(RG.SABER_CELL), "jamais la cellule du sabre")
    local plan, total = RG.plan({ [RG.CELL] = 3, [RG.RRG_CELL] = 10 }, 5)
    check(total == 5 and #plan == 2 and plan[1].type == RG.CELL and plan[1].n == 3 and plan[2].n == 2, "plan : les nôtres d'abord")
    local plan2, t2 = RG.plan({ [RG.CELL] = 0 }, 4)
    check(t2 == 0 and #plan2 == 0, "plan vide sans cellule")
    gen.power = 0.2; gen.fuel = 10
    check(near(RG.hoursLeft(gen), 500), "autonomie : 10 / (0,2 x 0,1) = 500 h")
end)

case("action : insérer des cellules (solo)", function()
    local G, gen, p = setup("solo")
    local RG = G.RayGenerator
    giveCells(G, p, RG.CELL, 7)
    local a = G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 5)
    check(a:isValid(), "action valide")
    a:start(); a:update()
    check(a:complete() == true, "complete réussit")
    check(near(gen.fuel, 2.5), "5 cellules = 2,5")
    check(p.inv:getCountType(RG.CELL) == 2, "5 cellules retirées")
    check(#G.sent == 5, "chaque retrait envoyé aux joueurs")
    check(near(gen.md.RGEN_fuel, 2.5), "charge connue du serveur à jour")
    gen.fuel = 9.0
    local b = G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 20)
    check(b:complete() == true and near(gen.fuel, 10) and p.inv:getCountType(RG.CELL) == 0, "jamais plus que la place (2)")
    giveCells(G, p, RG.CELL, 3)
    check(not G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 1):isValid(), "plein : action refusée")
    check(G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 1):complete() == false, "plein : complete refuse")
    gen.fuel = 0
    giveCells(G, p, RG.SABER_CELL, 2)
    G.scriptItems["PlasmaSaber.SaberCell"] = true
    check(G.RGEN_InsertCellsAction:new(p, gen, RG.SABER_CELL, 2):complete() == false and gen.fuel == 0, "cellule du sabre refusée")
    local vg = G.newGenerator("Base.Generator", G.newSquare(1, 1, 0, nil, true))
    check(G.RGEN_InsertCellsAction:new(p, vg, RG.CELL, 1):complete() == false and vg.fuel == 0, "générateur du jeu refusé")
    check(G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 0):complete() == false, "0 cellule : rien")
    gen.index = -1
    check(G.RGEN_InsertCellsAction:new(p, gen, RG.CELL, 1):complete() == false, "générateur retiré : rien")
    check(a:getDuration() == 50 + 15 * 5, "durée 50 + 15 par cellule")
end)

case("essence refusée (ISAddFuel enveloppé)", function()
    local G, gen, p = setup("solo")
    local act = setmetatable({ generator = gen, character = p }, { __index = G.ISAddFuel })
    check(act:isValid() == false and not G._log.vanillaAddFuelValid, "isValid refuse l'essence")
    check(act:complete() == false and not G._log.vanillaAddFuelComplete, "complete refuse l'essence")
    local vg = G.newGenerator("Base.Generator", nil)
    local act2 = setmetatable({ generator = vg, character = p }, { __index = G.ISAddFuel })
    check(act2:isValid() == true and G._log.vanillaAddFuelValid, "générateur du jeu : action du jeu")
end)

case("multijoueur : l'action passe du joueur au serveur", function()
    local C = setup("client")
    local S, sgen, sp = setup("server")
    local cgen = C.newGenerator("RayGenerator.RayGenerator", C.newSquare(10, 20, 0, nil, false))
    local cp = C.newPlayer()
    local a = C.RGEN_InsertCellsAction:new(cp, cgen, C.RayGenerator.CELL, 4)
    -- NetTimedAction.set : champs nommés comme les paramètres de new (sans self)
    local names, values = {}, {}
    local i = 2
    while true do
        local n = debug.getlocal(C.RGEN_InsertCellsAction.new, i)
        if not n then break end
        table.insert(names, n); i = i + 1
    end
    check(#names == 4, "new a 4 paramètres après self")
    for k, n in ipairs(names) do
        local v = a[n]
        check(v ~= nil, "champ « " .. n .. " » envoyé au serveur")
        values[k] = v
    end
    -- le serveur recrée l'action avec SES objets (même case, même joueur)
    local map = { [cp] = sp, [cgen] = sgen }
    for k, v in ipairs(values) do values[k] = map[v] or v end
    giveCells(S, sp, S.RayGenerator.CELL, 6)
    local sa = S.RGEN_InsertCellsAction:new(table.unpack(values))
    check(sa:complete() == true and near(sgen.fuel, 2.0) and sp.inv:getCountType(S.RayGenerator.CELL) == 2,
        "le serveur retire 4 cellules et ajoute 2,0")
    check(cgen.fuel == 0, "le joueur ne change rien lui-même")
end)

case("serveur : Cœur du Visiteur (Knox Visitor) dans le même bâtiment", function()
    -- Bug de la 0.2.1 : chaque mod comptait l'autre comme un générateur qui fume, et personne n'effaçait les fumées.
    local G, gen, p, b, sq = setup("server")
    local S = G.RayGenerator.Server
    local core = G.newGenerator("KnoxVisitor.VisitorCore", G.newSquare(12, 20, 0, b, false))
    core.activated = true
    gen.activated = true
    table.insert(G.processList, core); table.insert(G.processList, gen)
    G.fire("LoadGridsquare", sq)
    b.toxic = true
    G.fire("OnTick")
    check(b.toxic == false, "Cœur sans fumées (option par défaut) : il ne compte pas, fumées effacées")
    -- option « énergie sans fin » de Knox Visitor coupée : le Cœur brûle de l'essence et fume
    G.SandboxVars.KnoxVisitor = { CoreEnabled = false }
    S.gasCache = {}
    b.toxic = true
    G.fire("OnTick")
    check(b.toxic == true, "Cœur à l'essence (CoreEnabled coupée) : fumées gardées")
    G.SandboxVars.KnoxVisitor = { CoreEnabled = true }
    S.gasCache = {}
    G.fire("OnTick")
    check(b.toxic == false, "CoreEnabled remise : fumées effacées")
    -- un générateur à essence en plus : il compte toujours
    local vg = G.newGenerator("Base.Generator", G.newSquare(13, 20, 0, b, false))
    vg.activated = true
    table.insert(G.processList, vg)
    S.gasCache = {}
    b.toxic = true
    G.fire("OnTick")
    check(b.toxic == true, "Cœur + générateur à essence : fumées gardées")
    -- sans Knox Visitor : aucun générateur n'a ce type, rien ne change pour les autres
    check(G.RayGenerator.isFumelessCore(vg) == false, "un générateur à essence n'est pas un Cœur")
    check(G.RayGenerator.isFumelessCore(gen) == false, "le générateur à rayons n'est pas un Cœur")
end)

case("serveur : fumées, charge, registre", function()
    local G, gen, p, b, sq = setup("server")
    local S = G.RayGenerator.Server
    check(S ~= nil, "le serveur charge RGEN_Server")
    G.fire("LoadGridsquare", sq)
    local n = 0
    for _ in pairs(S.known) do n = n + 1 end
    check(n == 1, "générateur trouvé au chargement de sa case")
    check(near(gen.md.RGEN_fuel, 0), "charge connue notée")
    -- fumées : seul générateur allumé
    gen.activated = true; b.toxic = true
    G.fire("OnTick")
    check(b.toxic == false and b.setCalls == 1, "fumées effacées")
    G.fire("OnTick")
    check(b.setCalls == 1, "pas de paquet si rien ne change")
    -- un générateur à essence allumé dans le même bâtiment
    local vg = G.newGenerator("Base.Generator", G.newSquare(11, 20, 0, b, false))
    vg.activated = true
    table.insert(G.processList, vg); table.insert(G.processList, gen)
    S.gasCache = {}
    b.toxic = true
    G.fire("OnTick")
    check(b.toxic == true, "fumées du générateur à essence gardées")
    local calls = G.processCalls
    for _ = 1, 10 do G.fire("OnTick") end
    check(G.processCalls == calls, "pas de recherche à chaque tick (cache)")
    check(b.toxic == true, "toujours toxique avec l'essence")
    vg.activated = false
    G.fire("EveryOneMinute")
    G.fire("OnTick")
    check(b.toxic == false, "essence éteinte : fumées effacées")
    -- éteint : rien
    gen.activated = false; b.toxic = true; S.gasCache = {}
    G.fire("OnTick")
    check(b.toxic == true, "générateur à rayons éteint : on ne touche à rien")
    -- option NoFumes coupée
    gen.activated = true; G.SandboxVars.RayGenerator.NoFumes = false
    G.fire("OnTick")
    check(b.toxic == true, "option NoFumes coupée : fumées gardées")
    G.SandboxVars.RayGenerator.NoFumes = nil
    -- dehors (pas de bâtiment)
    local g2 = G.newGenerator("RayGenerator.RayGenerator", G.newSquare(50, 50, 0, nil, true))
    g2.activated = true
    S.register(g2)
    G.fire("OnTick")
    -- charge : hausse refusée, baisse suivie
    gen.fuel = 4; gen.md.RGEN_fuel = 4
    gen.fuel = 7          -- valeur envoyée par un joueur (syncIsoObjectReceive)
    G.fire("OnTick")
    check(near(gen.fuel, 4), "hausse sans cellules annulée")
    gen.fuel = 3.9
    G.fire("OnTick")
    check(near(gen.md.RGEN_fuel, 3.9), "consommation suivie")
    -- nouveau générateur posé : trouvé par la liste des objets mis à jour
    local g3 = G.newGenerator("RayGenerator.RayGenerator", G.newSquare(60, 60, 0, nil, true))
    table.insert(G.processList, g3)
    G.fire("EveryOneMinute")
    check(S.known["60,60,0"] == g3, "générateur posé trouvé chaque minute")
    check(S.known["11,20,0"] == nil, "générateur du jeu jamais enregistré")
    -- générateur ramassé
    g3.index = -1; g2.index = -1
    G.fire("OnTick")
    check(S.known["60,60,0"] == nil and S.known["50,50,0"] == nil, "générateurs retirés oubliés")
end)

case("joueur : le dossier server/ ne fait rien", function()
    local G = setup("client")
    check(G.RayGenerator.Server == nil, "pas de surveillance chez un joueur")
    check(G.events.OnTick == nil, "pas d'OnTick chez un joueur")
end)

case("joueur : menu « Insérer des cellules »", function()
    local G, gen, p = setup("client")
    local RG, C = G.RayGenerator, G.RayGenerator.Client
    G.players[0] = p
    local function menu()
        local ctx = G.newMenu()
        local genOpt = ctx:addOption("ContextMenu_Generator", {}, nil)
        local sub = G.newMenu()
        ctx:addSubMenu(genOpt, sub)
        local info = sub:addOption("ContextMenu_GeneratorInfo", {}, nil)
        info.toolTip = G.ISWorldObjectContextMenu.addToolTip()
        return ctx, sub, info
    end
    -- l'option « Ajouter du carburant » du jeu n'est jamais ajoutée
    G.ISWorldObjectContextMenu.onAddFuelGenerator({}, nil, gen, 0, G.newMenu())
    check(not G._log.vanillaOnAddFuel, "pas d'essence au menu de notre générateur")
    G.ISWorldObjectContextMenu.onAddFuelGenerator({}, nil, G.newGenerator("Base.Generator", nil), 0, G.newMenu())
    check(G._log.vanillaOnAddFuel, "menu du jeu pour les autres")
    G.ISWorldObjectContextMenu.doAddFuelGenerator({}, gen, {}, nil, 0)
    check(not G._log.vanillaDoAddFuel, "pas de remplissage d'essence")
    -- sans cellules
    local ctx, sub, info = menu()
    local opt = C.addCellsMenu(0, ctx, {}, gen)
    check(opt and opt.notAvailable and opt.toolTip.description == "Tooltip_RGEN_NoCells", "sans cellules : grisé")
    check(info.toolTip.name == "IGUI_RGEN_Type", "titre des infobulles : Générateur à rayons")
    -- 7 cellules, dont 4 dans un sac
    giveCells(G, p, RG.CELL, 3); giveCells(G, p, RG.CELL, 4, true)
    ctx, sub = menu()
    opt = C.addCellsMenu(0, ctx, {}, gen)
    check(opt and not opt.notAvailable and opt.subOption, "avec cellules : sous-menu")
    local m = sub:getSubMenu(opt.subOption)
    local labels = {}
    for _, o in ipairs(m.options) do table.insert(labels, o.name) end
    check(#labels == 3 and labels[1] == "ContextMenu_RGEN_InsertOne" and labels[2] == "ContextMenu_RGEN_InsertN|5"
        and labels[3] == "ContextMenu_RGEN_InsertAll|7", "choix 1 / 5 / remplir 7 : " .. table.concat(labels, ","))
    -- clic sur « remplir »
    local o = m.options[3]
    o.onSelect(o.target, table.unpack(o.params))
    check(#G.transfers == 7, "cellules d'abord mises dans l'inventaire principal")
    check(#G.queue == 1 and G.queue[1].count == 7 and G.queue[1].cellType == RG.CELL and G.queue[1].generator == gen,
        "une action de 7 cellules")
    check(p.inv:getCountType(RG.CELL) == 7, "toutes dans l'inventaire principal")
    -- plein
    gen.fuel = 10
    ctx = menu()
    opt = C.addCellsMenu(0, ctx, {}, gen)
    check(opt and opt.notAvailable and opt.toolTip.description == "Tooltip_RGEN_Full", "plein : grisé")
    -- événement : seulement notre générateur
    gen.fuel = 0
    ctx, sub = menu()
    G.ISWorldObjectContextMenu.fetchVars.generator = G.newGenerator("Base.Generator", nil)
    G.fire("OnFillWorldObjectContextMenu", 0, ctx, {}, false)
    check(#sub.options == 1, "rien d'ajouté au menu d'un générateur du jeu")
    G.ISWorldObjectContextMenu.fetchVars.generator = gen
    G.fire("OnFillWorldObjectContextMenu", 0, ctx, {}, false)
    check(#sub.options == 2, "option ajoutée à notre générateur")
end)

case("joueur : fenêtre d'infos", function()
    local G, gen = setup("client")
    gen.fuel = 6.3; gen.activated = true; gen.power = 0.2
    local t = G.ISGeneratorInfoWindow.getRichText(gen, true)
    check(t:find("IGUI_RGEN_Cells|12|20|63", 1, true) ~= nil, "cellules et pourcentage : " .. t)
    check(t:find("IGUI_RGEN_DaysLeft|13", 1, true) ~= nil, "autonomie en jours (315 h)")
    check(t:find("IGUI_RGEN_NoFumes", 1, true) ~= nil and not t:find("IsToxic", 1, true), "pas d'avertissement de fumées")
    check(not G._log.vanillaRichText, "texte du jeu pas utilisé")
    G.ISGeneratorInfoWindow.getRichText(G.newGenerator("Base.Generator", nil), true)
    check(G._log.vanillaRichText, "texte du jeu pour les autres")
    local short = G.ISGeneratorInfoWindow.getRichText(gen, false)
    check(short:find("IGUI_RGEN_NoFumes", 1, true) ~= nil, "infobulle courte : sans fumées")
    G.SandboxVars.RayGenerator.NoFumes = false
    check(G.ISGeneratorInfoWindow.getRichText(gen, false):find("IGUI_Generator_IsToxic", 1, true) ~= nil,
        "option coupée : avertissement du jeu")
    local w = { panel = { setName = function(self, n) self.name = n end } }
    G.ISGeneratorInfoWindow.setObject(w, gen)
    check(w.panel.name == "IGUI_RGEN_Type", "titre de la fenêtre")
end)

case("butin : listes, multiplicateur", function()
    local G = setup("server")
    G.fire("OnPreDistributionMerge")
    local l = G.ProceduralDistributions.list.CrateGenerator.items
    local found = {}
    for i = 1, #l - 1, 2 do found[l[i]] = l[i + 1] end
    check(found["RayGenerator.RayGeneratorMagazine"] == 1 and found["RayGenerator.RayCell"] == 4, "revue 1, cellules 4")
    -- 0.2.0 : le carton de la commande 58-K, seulement à l'usine de radios (et ses pièces d'expédition)
    local rf = G.ProceduralDistributions.list.RadioFactoryComponents.items
    local rfound = {}
    for i = 1, #rf - 1, 2 do rfound[rf[i]] = rf[i + 1] end
    check(rfound["RayGenerator.RayCellBox"] == 3 and found["RayGenerator.RayCellBox"] == nil, "carton 58-K : usine de radios (3), pas ailleurs")
    G.SandboxVars.RayGenerator.LootMultiplier = 0
    G.fire("OnInitGlobalModData")
    local any = false
    for _, lst in pairs(G.ProceduralDistributions.list) do
        for i = 1, #lst.items, 2 do if lst.items[i]:find("^RayGenerator%.") then any = true end end
    end
    check(not any and G.parses == 1, "multiplicateur 0 : retiré, listes relues (serveur)")
    G.SandboxVars.RayGenerator.LootMultiplier = 2
    G.fire("OnInitGlobalModData")
    l = G.ProceduralDistributions.list.CrateGenerator.items
    found = {}
    for i = 1, #l - 1, 2 do found[l[i]] = l[i + 1] end
    check(found["RayGenerator.RayCell"] == 8 and l[1] == "Base.Vanilla", "multiplicateur 2, objets du jeu gardés")
    local C = setup("client")
    C.fire("OnPreDistributionMerge")
    C.SandboxVars.RayGenerator.LootMultiplier = 3
    C.fire("OnInitGlobalModData")
    check(C.parses == 0, "un joueur ne relit pas les listes")
end)

-- ============================================================================ contrôles des fichiers
local function listFiles(dir, ext)
    local out = {}
    local p = io.popen('find "' .. dir .. '" -type f -name "*' .. ext .. '"')
    for l in p:lines() do table.insert(out, l) end
    p:close()
    table.sort(out)
    return out
end

-- Une clé par ligne (le format des fichiers du mod) : un \"…\": dans un texte n'est pas pris pour une clé.
local function jsonKeys(path)
    local keys = {}
    for line in readFile(path):gmatch("[^\n]+") do
        local k = line:match('^%s*"([^"]+)"%s*:')
        if k then keys[k] = true end
    end
    return keys
end

-- Langues livrées (décembre 2026) : EN, FR, puis ES (copié dans ES_MX, ES_CL et AR), PTBR, RU, CN.
local LANGS = { "FR", "ES", "ES_MX", "ES_CL", "AR", "PTBR", "RU", "CN" }

case("fichiers : Lua (Kahlua), traductions, scripts", function()
    local en, tr = {}, {}
    for _, f in ipairs(listFiles(LUA .. "shared/Translate/EN", ".json")) do for k in pairs(jsonKeys(f)) do en[k] = true end end
    -- chaque langue : mêmes fichiers et mêmes clés que EN, fichier par fichier ; Mod.json traduit la description
    -- du mod.info dans le gestionnaire de mods (Translator.readModTranslation)
    for _, lang in ipairs(LANGS) do
        tr[lang] = {}
        for _, f in ipairs(listFiles(LUA .. "shared/Translate/EN", ".json")) do
            local name = f:match("([^/]+)%.json$")
            local path = LUA .. "shared/Translate/" .. lang .. "/" .. name .. ".json"
            local ok, keys = pcall(jsonKeys, path)
            check(ok, lang .. " : fichier absent " .. name .. ".json")
            if ok then
                local ref = jsonKeys(f)
                for k in pairs(ref) do check(keys[k], lang .. "/" .. name .. " : clé absente " .. k) end
                for k in pairs(keys) do check(ref[k], lang .. "/" .. name .. " : clé absente en EN " .. k); tr[lang][k] = true end
            end
        end
        if lang ~= "FR" then -- FR : pas de Mod.json (la description de mod.info est en anglais)
            local mod = io.open(LUA .. "shared/Translate/" .. lang .. "/Mod.json", "rb")
            check(mod and mod:read("a"):find('"description"', 1, true), lang .. " : Mod.json avec la description")
            if mod then mod:close() end
        end
    end
    for _, f in ipairs(listFiles(LUA, ".lua")) do
        local rel = f:sub(#LUA + 1)
        local s = MUTATION and MUTATION[1] == rel and source(rel) or readFile(f)
        local code = s:gsub("%-%-[^\n]*", "")
        check(not code:find("[^%w_]next%s*%("), rel .. " : next() n'existe pas dans Kahlua")
        check(not code:find("[^%w_]goto[^%w_]"), rel .. " : pas de goto")
        check(not code:find("math%.random"), rel .. " : pas de math.random")
        for str in code:gmatch('"([^"\n]*)"') do
            check(not str:find("[\128-\255]"), rel .. " : caractère non ASCII dans une chaîne : " .. str)
            if (str:match("^[A-Z][%w]*_RGEN_[%w_]+$") and not str:match("^Item_")) or str:match("^IGUI_RGEN_") then
                check(en[str], rel .. " : clé de traduction manquante en EN : " .. str)
                for _, lang in ipairs(LANGS) do
                    check(tr[lang][str], rel .. " : clé de traduction manquante en " .. lang .. " : " .. str)
                end
            end
        end
    end
    -- scripts
    local scripts = ""
    for _, f in ipairs(listFiles(MEDIA .. "scripts", ".txt")) do scripts = scripts .. readFile(f) end
    -- 0.2.0 : le carton de cellules prend le colis générique du jeu (comme Base.BatteryBox) : une icône et un modèle
    -- du jeu, à prouver par les scripts du jeu (les images sont dans ses .pack)
    local VANILLA_LOOK = { Parcel_Small_Food = "Icon = Parcel_Small_Food,", ["Base.Parcel_Food_Small"] = "WorldStaticModel = Parcel_Food_Small," }
    local gameItems = io.open(os.getenv("HOME") .. "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media/scripts/generated/items/normal.txt", "rb")
    local gameItemsText = gameItems and gameItems:read("a") or nil
    if gameItems then gameItems:close() end
    for icon in scripts:gmatch("Icon = ([%w_]+)") do
        if VANILLA_LOOK[icon] then
            check(gameItemsText == nil or gameItemsText:find(VANILLA_LOOK[icon], 1, true), "icône du jeu inconnue : " .. icon)
        else
            check(io.open(MEDIA .. "textures/Item_" .. icon .. ".png"), "icône manquante : " .. icon)
        end
    end
    for model in scripts:gmatch("WorldStaticModel = (Base%.[%w_]+)") do
        check(VANILLA_LOOK[model] and (gameItemsText == nil or gameItemsText:find(VANILLA_LOOK[model], 1, true)), "modèle du jeu inconnu : " .. model)
    end
    -- le carton : un double-clic le déballe en 12 cellules (comme les boîtes de 12 du jeu)
    local box = scripts:match("item RayCellBox%s*(%b{})") or ""
    local unpack = scripts:match("craftRecipe RGEN_UnpackRayCellBox%s*(%b{})") or ""
    check(box:find("DoubleClickRecipe = RGEN_UnpackRayCellBox,", 1, true), "carton : double-clic = déballer")
    check(unpack:find("item 1 [RayGenerator.RayCellBox]", 1, true) and unpack:find("item 12 RayGenerator.RayCell,", 1, true)
        and unpack:find("timedAction = UnPackBox_Small,", 1, true), "déballer : 1 carton -> 12 cellules, action du jeu")
    for mesh in scripts:gmatch("mesh = RayGenerator/([%w_]+)") do
        check(io.open(MEDIA .. "models_X/RayGenerator/" .. mesh .. ".x"), "maillage manquant : " .. mesh)
    end
    for tex in scripts:gmatch("texture = RayGenerator/([%w_]+)") do
        check(io.open(MEDIA .. "textures/RayGenerator/" .. tex .. ".png"), "texture manquante : " .. tex)
    end
    for snd in scripts:gmatch("file = media/sound/([%w_]+%.wav)") do
        check(io.open(MEDIA .. "sound/" .. snd), "son manquant : " .. snd)
    end
    local function named(key)
        if not en[key] then return false end
        for _, lang in ipairs(LANGS) do if not tr[lang][key] then return false end end
        return true
    end
    for name in scripts:gmatch("craftRecipe ([%w_]+)") do check(named(name), "recette sans nom dans une langue : " .. name) end
    for name in scripts:gmatch("\n    item ([%w_]+)\n") do
        check(named("RayGenerator." .. name), "objet sans nom dans une langue : " .. name)
    end
    check(scripts:find("WorldObjectSprite = appliances_misc_01_1,", 1, true) and scripts:find("spriteModel appliances_misc_01_1", 1, true),
        "tuile du générateur et modèle liés")
    check(scripts:find("SoundRadius = 4,", 1, true) and scripts:find("ConditionLowerChanceOneIn = 120,", 1, true), "bruit 4, usure 1/120")
    check(not scripts:find("RayGenerator%.Generator"), "le nom d'objet ne contient pas « .Generator »")
    local opts = readFile(MEDIA .. "sandbox-options.txt")
    for o in opts:gmatch("option RayGenerator%.([%w_]+)") do
        check(named("Sandbox_RayGenerator_" .. o) and named("Sandbox_RayGenerator_" .. o .. "_tooltip"),
            "option sans texte dans une langue : " .. o)
    end
    -- toutes les listes de butin existent dans le jeu (si le jeu est installé)
    local game = os.getenv("HOME") .. "/Library/Application Support/Steam/steamapps/common/ProjectZomboid/Project Zomboid.app/Contents/Java/media/lua/server/Items/ProceduralDistributions.lua"
    local fh = io.open(game, "rb")
    if fh then
        local pd = fh:read("a"); fh:close()
        local loot = source("server/RayGenerator/RGEN_Loot.lua")
        for name in loot:gmatch('{ [%d%.]+,%s*"([%w_]+)" }') do
            check(pd:find("\n%s*" .. name .. "%s*=%s*{"), "liste de butin inconnue du jeu : " .. name)
        end
    end
end)

-- ============================================================================ lancement
local function runAll()
    failures = 0
    for _, c in ipairs(CASES) do
        current = c.name
        local ok, err = pcall(c.fn)
        if not ok then
            failures = failures + 1
            if not MUTATION then print("  ERREUR [" .. c.name .. "] " .. tostring(err)) end
        end
    end
    return failures
end

local MUTATIONS = {
    { "shared/RayGenerator/RGEN_Core.lua", "return obj:getGeneratorItemType() == RG.ITEM", "return true" },
    { "shared/RayGenerator/RGEN_Core.lua", "if n < 5 then n = 5 end", "" },
    { "shared/RayGenerator/RGEN_Core.lua", "math.floor(room / RG.cellFuel(gen) + RG.EPS)", "math.ceil(room / RG.cellFuel(gen))" },
    { "shared/RayGenerator/RGEN_Core.lua", 'RG.sandbox("RayGunCells", true) == true and ', "" },
    { "shared/RayGenerator/RGEN_Core.lua", "local n = math.min(have, want - total)", "local n = have" },
    { "shared/RayGenerator/RGEN_Core.lua", "return maxFuel / RG.cellsPerTank()", "return maxFuel / 10" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "local n = math.min(want, RG.cellsThatFit(gen), inv:getCountType(self.cellType))", "local n = want" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "sendRemoveItemFromContainer(inv, cell)", "" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "    RG.rememberFuel(gen)\n", "" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "if not validGenerator(gen) or not RG.isCellType(self.cellType) then return false end", "" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "o.cellType = cellType", "o.cell_type = cellType" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "    if RG.isRayGenerator(self.generator) then return false end\n    return vanillaAddFuelIsValid(self)", "    return vanillaAddFuelIsValid(self)" },
    { "shared/TimedActions/RayGenerator/RGEN_InsertCellsAction.lua", "    if RG.isRayGenerator(self.generator) then return false end\n    return vanillaAddFuelComplete(self)", "    return vanillaAddFuelComplete(self)" },
    { "server/RayGenerator/RGEN_Server.lua", "if isClient() then return end", "" },
    { "server/RayGenerator/RGEN_Server.lua", "\n                and not RG.isFumelessCore(o) then", " then" },
    { "shared/RayGenerator/RGEN_Core.lua", "return not (vars ~= nil and vars.CoreEnabled == false)", "return true" },
    { "shared/RayGenerator/RGEN_Core.lua", "if obj:getGeneratorItemType() ~= RG.KV_CORE then return false end", "" },
    { "server/RayGenerator/RGEN_Server.lua", "        if gas then return false end\n", "" },
    { "server/RayGenerator/RGEN_Server.lua", "if not RG.noFumes() or not gen:isActivated() then return false end", "if not gen:isActivated() then return false end" },
    { "server/RayGenerator/RGEN_Server.lua", "        gen:setFuel(last)\n", "" },
    { "server/RayGenerator/RGEN_Server.lua", "untilTick = S.tick + S.CACHE_TICKS", "untilTick = S.tick - 1" },
    { "server/RayGenerator/RGEN_Server.lua", "if not RG.isRayGenerator(gen) then return false end", "" },
    { "server/RayGenerator/RGEN_Server.lua", "Events.LoadGridsquare.Add(S.onLoadGridsquare)", "" },
    { "server/RayGenerator/RGEN_Server.lua", "            S.known[k] = nil\n", "" },
    { "client/RayGenerator/RGEN_Client.lua", "    if RG.isRayGenerator(generator) then return end\n    return vanillaOnAddFuel", "    return vanillaOnAddFuel" },
    { "client/RayGenerator/RGEN_Client.lua", "if fit < 1 then", "if fit < 0 then" },
    { "client/RayGenerator/RGEN_Client.lua", "            ISInventoryPaneContextMenu.transferIfNeeded(playerObj, items:get(i))\n", "" },
    { "client/RayGenerator/RGEN_Client.lua", 'fumes = " <GREEN> " .. getText("IGUI_RGEN_NoFumes")', 'fumes = " <RED> " .. getText("IGUI_Generator_IsToxic")' },
    { "client/RayGenerator/RGEN_Client.lua", "if not RG.isRayGenerator(gen) then return end", "" },
    { "client/RayGenerator/RGEN_Client.lua", "local key = (#RG.cellTypes() > 1) and", "local key = true and" },
    { "server/RayGenerator/RGEN_Loot.lua", "table.insert(list.items, e[1] * multiplier)", "table.insert(list.items, e[1])" },
    { "server/RayGenerator/RGEN_Loot.lua", "if not isClient() then", "if true then" },
    { "server/RayGenerator/RGEN_Loot.lua", '{ 4, "CrateGenerator" },', '{ 4, "CrateGenerators" },' },
    { "server/RayGenerator/RGEN_Loot.lua", '{ 3, "RadioFactoryComponents" },', '{ 3, "RadioFactoryComponent" },' },
    { "server/RayGenerator/RGEN_Loot.lua", '    ["RayGenerator.RayCellBox"] = {', '    ["RayGenerator.RayCellBx"] = {' },
    { "client/RayGenerator/RGEN_Client.lua", 'getText("ContextMenu_RGEN_InsertAll", n)', 'getText("ContextMenu_RGEN_Fill", n)' },
}

if arg and arg[1] == "--mutations" then
    MUTATION = nil
    assert(runAll() == 0, "le banc doit d'abord passer sans mutation")
    local survived = 0
    for i, m in ipairs(MUTATIONS) do
        MUTATION = m
        local f = runAll()
        if f == 0 then
            survived = survived + 1
            print(string.format("  SURVIT %2d  %s : %s", i, m[1], m[2]:gsub("\n", " ")))
        end
    end
    MUTATION = nil
    print(string.format("%d mutations, %d attrapées, %d survivantes", #MUTATIONS, #MUTATIONS - survived, survived))
    os.exit(survived == 0 and 0 or 1)
else
    local f = runAll()
    local n = 0
    for _ in ipairs(CASES) do n = n + 1 end
    print(string.format("%d cas (solo, serveur, joueur) : %s", n, f == 0 and "TOUT OK" or (f .. " échec(s)")))
    os.exit(f == 0 and 0 or 1)
end
