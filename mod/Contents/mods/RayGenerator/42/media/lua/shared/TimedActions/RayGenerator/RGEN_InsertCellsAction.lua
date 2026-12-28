-- Ray Generator : insérer des cellules dans le générateur à rayons (action avec barre de progression).
--
-- Schéma des actions du jeu en Build 42 (comme ISAddFuel, que celle-ci remplace pour notre générateur) :
--   start / update / perform / stop : chez le joueur (animation, son) ;
--   complete : en solo, ou sur le SERVEUR en multijoueur (LuaTimedActionNew.complete : jamais chez un client).
-- En multijoueur, le joueur envoie l'action au serveur avec les arguments de new (NetTimedAction.set lit les
-- champs nommés comme les paramètres de new : generator, cellType, count) ; le serveur la recrée et appelle
-- complete. Le serveur ne rappelle pas isValid : complete revérifie donc tout (générateur, place, cellules).
--
-- Les cellules doivent être dans l'inventaire principal : le menu les y apporte d'abord. Les favorites restent au joueur.
-- Le menu « Ajouter du carburant » du jeu ne sert plus pour notre générateur : l'essence est refusée ici aussi,
-- au cas où une action ISAddFuel arriverait quand même (joueur modifié, autre mod).

require "TimedActions/ISBaseTimedAction"
require "TimedActions/ISAddFuel"
require "RayGenerator/RGEN_Core"

local RG = RayGenerator

RGEN_InsertCellsAction = ISBaseTimedAction:derive("RGEN_InsertCellsAction")

local function validGenerator(gen)
    return gen ~= nil and gen:getObjectIndex() ~= -1 and RG.isRayGenerator(gen)
end

-- 0.2.6 : en multijoueur, le serveur retire les cellules et remplit (complete) avant que l'action ne finisse chez le
-- joueur ; recomptées à chaque image chez lui, les cellules manquaient, l'action s'arrêtait (stop) au lieu de finir,
-- et stop vide toute la file : la seconde action de « Remplir » (les cellules du Retro Ray Gun) disparaissait (banc
-- du 17/12/2026, partie hébergée : 5 cellules à rayons mises, les 5 cellules d'énergie restées dans l'inventaire).
-- Une fois l'action commencée chez un joueur, seuls le générateur et le type comptent : complete revérifie le reste
-- sur le serveur (comme ISInsertMagazine du jeu, qui ne revérifie ses objets que hors d'un jeu de joueur).
function RGEN_InsertCellsAction:isValid()
    if not validGenerator(self.generator) then return false end
    if not RG.isCellType(self.cellType) then return false end
    if isClient() and self.begun then return true end
    if RG.cellsThatFit(self.generator) < 1 then return false end
    return #RG.freeCells(self.character:getInventory(), self.cellType) > 0
end

function RGEN_InsertCellsAction:waitToStart()
    self.character:faceThisObject(self.generator)
    return self.character:shouldBeTurning()
end

function RGEN_InsertCellsAction:update()
    self.character:faceThisObject(self.generator)
    self.character:setMetabolicTarget(Metabolics.LightDomestic)
end

function RGEN_InsertCellsAction:start()
    self.begun = true
    self:setActionAnim("Loot")
    self.character:SetVariable("LootPosition", "Low")
    self.character:reportEvent("EventLootItem")
    self.sound = self.character:playSound("RGEN_CellsIn")
end

function RGEN_InsertCellsAction:stop()
    if self.sound and self.sound ~= 0 then self.character:stopOrTriggerSound(self.sound) end
    ISBaseTimedAction.stop(self)
end

function RGEN_InsertCellsAction:perform()
    ISBaseTimedAction.perform(self)
end

-- Là où le jeu décide (solo ou serveur) : retire les cellules et ajoute leur charge.
function RGEN_InsertCellsAction:complete()
    local gen = self.generator
    if not validGenerator(gen) or not RG.isCellType(self.cellType) then return false end
    local inv = self.character:getInventory()
    local want = math.floor(tonumber(self.count) or 0)
    local cells = RG.freeCells(inv, self.cellType)   -- sans les favorites (0.2.7)
    local n = math.min(want, RG.cellsThatFit(gen), #cells)
    if not (n >= 1) then return false end        -- 0.2.10 : aussi un nombre qui n'en est pas un (0/0, jeu modifié)
    for i = 1, n do
        local cell = cells[i]
        self.character:removeFromHands(cell)
        inv:Remove(cell)
        sendRemoveItemFromContainer(inv, cell)
    end
    gen:setFuel(gen:getFuel() + n * RG.cellFuel(gen))   -- setFuel envoie la valeur aux joueurs (sync)
    RG.rememberFuel(gen)
    RG.log("cells in: " .. n .. " x " .. self.cellType .. ", fuel " .. string.format("%.2f", gen:getFuel()))
    return true
end

function RGEN_InsertCellsAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 50 + 15 * math.max(1, math.floor(tonumber(self.count) or 1))
end

function RGEN_InsertCellsAction:new(character, generator, cellType, count)
    local o = ISBaseTimedAction.new(self, character)
    o.generator = generator
    o.cellType = cellType
    o.count = count
    o.stopOnWalk = true
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

-- Pas d'essence dans le générateur à rayons (l'action du jeu échoue avant de commencer, partout).
local vanillaAddFuelIsValid = ISAddFuel.isValid
function ISAddFuel:isValid()
    if RG.isRayGenerator(self.generator) then return false end
    return vanillaAddFuelIsValid(self)
end

local vanillaAddFuelComplete = ISAddFuel.complete
function ISAddFuel:complete()
    if RG.isRayGenerator(self.generator) then return false end
    return vanillaAddFuelComplete(self)
end
