local QBCore = nil
local ESX    = nil

local function DetectFramework()
    local fw = Config.Framework

    if fw ~= 'auto' then
        -- Manual override: just initialise the chosen framework object
        if fw == 'qb' then
            QBCore = exports['qb-core']:GetCoreObject()
        elseif fw == 'esx' then
            ESX = exports['es_extended']:getSharedObject()
        end
        return fw
    end

    -- Auto-detect: qbx_core → qb-core → es_extended
    if GetResourceState('qbx_core') == 'started' then
        return 'qbx'
    elseif GetResourceState('qb-core') == 'started' then
        QBCore = exports['qb-core']:GetCoreObject()
        return 'qb'
    elseif GetResourceState('es_extended') == 'started' then
        ESX = exports['es_extended']:getSharedObject()
        return 'esx'
    end

    return 'unknown'
end

Bridge = { framework = DetectFramework() }

print(('[vrf_groups] Framework: %s%s'):format(
    Bridge.framework,
    Config.Framework ~= 'auto' and ' (manual override)' or ' (auto-detected)'
))

function GetCharacterName(src)
    if Bridge.framework == 'qbx' then
        local ok, player = pcall(function() return exports['qbx_core']:GetPlayer(src) end)
        if ok and player and player.PlayerData and player.PlayerData.charinfo then
            local ci   = player.PlayerData.charinfo
            local name = ((ci.firstname or '') .. ' ' .. (ci.lastname or '')):match('^%s*(.-)%s*$')
            if name and name ~= '' then return name end
        end
    elseif Bridge.framework == 'qb' and QBCore then
        local Player = QBCore.Functions.GetPlayer(src)
        if Player and Player.PlayerData and Player.PlayerData.charinfo then
            local ci   = Player.PlayerData.charinfo
            local name = ((ci.firstname or '') .. ' ' .. (ci.lastname or '')):match('^%s*(.-)%s*$')
            if name and name ~= '' then return name end
        end
    elseif Bridge.framework == 'esx' and ESX then
        local xPlayer = ESX.GetPlayerFromId(src)
        if xPlayer then
            local name = xPlayer.getName()
            if name and name ~= '' then return name end
        end
    end
    return GetPlayerName(src)
end

function GetCitizenId(src)
    if Bridge.framework == 'qbx' then
        local ok, player = pcall(function() return exports['qbx_core']:GetPlayer(src) end)
        if ok and player and player.PlayerData then
            return player.PlayerData.citizenid
        end
    elseif Bridge.framework == 'qb' and QBCore then
        local Player = QBCore.Functions.GetPlayer(src)
        if Player and Player.PlayerData then
            return Player.PlayerData.citizenid
        end
    elseif Bridge.framework == 'esx' and ESX then
        local xPlayer = ESX.GetPlayerFromId(src)
        if xPlayer then return xPlayer.identifier end
    end
    return nil
end
