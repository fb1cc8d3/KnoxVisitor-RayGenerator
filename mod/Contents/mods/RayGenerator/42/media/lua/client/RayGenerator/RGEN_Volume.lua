-- Le réglage « Volume des sons » du jeu, pour les sons du mod (0.2.9).
--
-- En 42.23, ce réglage n'agit que sur les sons des banques du jeu. Un fichier .wav de mod joue dans un groupe à part
-- (FMODManager.channelGroupInGameNonBankSounds), que le jeu met en pause mais dont il ne règle jamais le volume : à 0 sur
-- 10, nos sons s'entendaient encore à pleine force (mesuré le 28/12/2026).
-- Le jeu a aussi un volume par son (GameSound.setUserVolume, celui de l'écran « Advanced » de ses options). Il ne compte
-- que si SystemDisabler.getEnableAdvancedSoundOptions() rend vrai. On l'allume et on y recopie le réglage, pour nos sons
-- seulement ; ceux du jeu et des autres mods gardent le leur (1).
-- Suivi à chaque tick : un réglage changé en cours de partie agit tout de suite, aussi sur un son en boucle.

local PREFIX = "RGEN_"
local sounds, last = nil, nil

local function ours()
    local list = {}
    local categories = GameSounds.getCategories()
    for i = 0, categories:size() - 1 do
        local all = GameSounds.getSoundsInCategory(categories:get(i))
        for j = 0, all:size() - 1 do
            local sound = all:get(j)
            if string.sub(sound:getName(), 1, #PREFIX) == PREFIX then table.insert(list, sound) end
        end
    end
    return list
end

local function follow()
    local volume = getCore():getOptionSoundVolume()
    if volume == last then return end
    last = volume
    sounds = sounds or ours()
    if not SystemDisabler.getEnableAdvancedSoundOptions() then SystemDisabler.setEnableAdvancedSoundOptions(true) end
    for _, sound in ipairs(sounds) do sound:setUserVolume(volume / 10) end
end

Events.OnTick.Add(follow)
