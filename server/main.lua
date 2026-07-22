Groups = Groups or {}
PlayerGroups = PlayerGroups or {}
PendingInvites = PendingInvites or {}
DisconnectedPlayers = DisconnectedPlayers or {}
DisconnectedByCitizenId = DisconnectedByCitizenId or {}
InviteCooldowns = InviteCooldowns or {}

local GroupIdCounter = 0

function GenerateGroupId()
    GroupIdCounter = GroupIdCounter + 1
    return ('group_%d_%d'):format(GroupIdCounter, os.time())
end

local function NotifyPlayer(src, message, notifyType)
    TriggerClientEvent('vrf_groups:client:notify', src, message, notifyType or 'info')
end

function BroadcastToGroup(groupId, event, data)
    local group = Groups[groupId]
    if not group then return end
    
    for _, memberId in ipairs(group.members) do
        TriggerClientEvent(event, memberId, data)
    end
end

function SyncGroupState(groupId)
    local group = Groups[groupId]
    if not group then return end
    
    local syncData = {
        groupId = groupId,
        name = group.name,
        leader = group.leader,
        members = group.members,
        memberData = group.memberData,
        state = group.state,
        locked = group.locked,
        maxMembers = group.maxMembers,
        missionData = group.missionData,
        createdAt = group.createdAt
    }
    
    BroadcastToGroup(groupId, 'vrf_groups:client:syncState', syncData)
end

local function RemoveExpiredInvites()
    local currentTime = os.time()
    
    for inviteId, invite in pairs(PendingInvites) do
        if currentTime > invite.expiresAt then
            PendingInvites[inviteId] = nil
            TriggerClientEvent('vrf_groups:client:inviteExpired', invite.targetId, inviteId)
        end
    end
end

local function HandleDisconnectTimeout(groupId, playerId, citizenId)
    SetTimeout(Config.RejoinWindow * 1000, function()
        local group = Groups[groupId]
        if not group then
            DisconnectedPlayers[playerId] = nil
            if citizenId then DisconnectedByCitizenId[citizenId] = nil end
            return
        end

        if not DisconnectedPlayers[playerId] then
            if citizenId then DisconnectedByCitizenId[citizenId] = nil end
            return
        end

        local dcData = DisconnectedPlayers[playerId]
        if not dcData or os.time() >= dcData.rejoinDeadline then
            local memberIndex = nil
            for i, memberId in ipairs(group.members) do
                if memberId == playerId then
                    memberIndex = i
                    break
                end
            end

            if memberIndex then
                table.remove(group.members, memberIndex)
                group.memberData[tostring(playerId)] = nil
                PlayerGroups[playerId] = nil
                DisconnectedPlayers[playerId] = nil
                if citizenId then DisconnectedByCitizenId[citizenId] = nil end

                BroadcastToGroup(groupId, 'vrf_groups:client:memberRemoved', {
                    playerId = playerId,
                    reason = 'disconnect_timeout'
                })

                SyncGroupState(groupId)

                if #group.members == 0 then
                    Groups[groupId] = nil
                end
            else
            
                DisconnectedPlayers[playerId] = nil
                if citizenId then DisconnectedByCitizenId[citizenId] = nil end
            end
        end
    end)
end

function TransferLeadership(groupId, newLeaderId)
    local group = Groups[groupId]
    if not group then return false, 'group_not_found' end
    
    local oldLeader = group.leader
    
    if not group.memberData[tostring(newLeaderId)] then
        return false, 'not_a_member'
    end
    
    group.leader = newLeaderId
    group.memberData[tostring(oldLeader)].isLeader = false
    group.memberData[tostring(newLeaderId)].isLeader = true
    
    table.sort(group.members, function(a, b)
        if a == newLeaderId then return true end
        if b == newLeaderId then return false end
        return (group.memberData[tostring(a)] and group.memberData[tostring(a)].joinOrder or 0) < 
               (group.memberData[tostring(b)] and group.memberData[tostring(b)].joinOrder or 0)
    end)
    
    BroadcastToGroup(groupId, 'vrf_groups:client:leaderChanged', {
        oldLeader = oldLeader,
        newLeader = newLeaderId
    })
    
    SyncGroupState(groupId)
    
    return true
end

function FindNextLeader(groupId, excludePlayer)
    local group = Groups[groupId]
    if not group then return nil end
    
    local candidates = {}
    for _, memberId in ipairs(group.members) do
        if memberId ~= excludePlayer then
            local memberData = group.memberData[tostring(memberId)]
            if memberData then
                table.insert(candidates, {
                    id = memberId,
                    joinOrder = memberData.joinOrder
                })
            end
        end
    end
    
    table.sort(candidates, function(a, b)
        return a.joinOrder < b.joinOrder
    end)
    
    return candidates[1] and candidates[1].id or nil
end

AddEventHandler('playerDropped', function(reason)
    local src = source
    local groupId = PlayerGroups[src]

    if groupId and Groups[groupId] then
        local group = Groups[groupId]
        local citizenId = GetCitizenId(src)

        if group.leader == src then
            local newLeader = FindNextLeader(groupId, src)

            if newLeader then
                TransferLeadership(groupId, newLeader)
                NotifyPlayer(newLeader, 'You are now the group leader', 'success')
            end
        end

        local disconnectData = {
            groupId        = groupId,
            disconnectTime = os.time(),
            rejoinDeadline = os.time() + Config.RejoinWindow,
            memberData     = group.memberData[tostring(src)],
            oldSrc         = src,
            citizenId      = citizenId
        }

        DisconnectedPlayers[src] = disconnectData
        if citizenId then
            DisconnectedByCitizenId[citizenId] = disconnectData
        end

        HandleDisconnectTimeout(groupId, src, citizenId)

        BroadcastToGroup(groupId, 'vrf_groups:client:memberDisconnected', {
            playerId     = src,
            rejoinWindow = Config.RejoinWindow
        })
    end
    
    for inviteId, invite in pairs(PendingInvites) do
        if invite.inviter == src or invite.targetId == src then
            PendingInvites[inviteId] = nil
        end
    end
    
    InviteCooldowns[src] = nil
end)

AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
    local src = source
    
    local dcData = DisconnectedPlayers[src]
    if dcData and os.time() < dcData.rejoinDeadline then
        deferrals.update('Restoring group state...')
    end
end)

RegisterNetEvent('vrf_groups:server:playerLoaded', function()
    local src = source

   
    local citizenId = GetCitizenId(src)
    local dcData = nil
    if citizenId and DisconnectedByCitizenId[citizenId] then
        dcData = DisconnectedByCitizenId[citizenId]
    elseif DisconnectedPlayers[src] then
        dcData = DisconnectedPlayers[src]
    end

    if not dcData or os.time() >= dcData.rejoinDeadline then return end

    local group = Groups[dcData.groupId]
    if not group then
        DisconnectedPlayers[dcData.oldSrc or src] = nil
        if citizenId then DisconnectedByCitizenId[citizenId] = nil end
        return
    end

    local oldSrc = dcData.oldSrc or src

    if oldSrc ~= src then
       
        local replaced = false
        for i, memberId in ipairs(group.members) do
            if memberId == oldSrc then
                group.members[i] = src
                replaced = true
                break
            end
        end
        if not replaced then
            
            table.insert(group.members, src)
        end
      
        local mData = dcData.memberData or group.memberData[tostring(oldSrc)]
        if mData then
            mData.id   = src
            mData.name = GetCharacterName(src)
            group.memberData[tostring(src)]    = mData
            group.memberData[tostring(oldSrc)] = nil
        end
        PlayerGroups[oldSrc] = nil
    else

        local found = false
        for _, memberId in ipairs(group.members) do
            if memberId == src then found = true; break end
        end
        if not found then table.insert(group.members, src) end
        local mData = dcData.memberData or group.memberData[tostring(src)]
        if mData then
            mData.id   = src
            mData.name = GetCharacterName(src)
            group.memberData[tostring(src)] = mData
        end
    end

    PlayerGroups[src] = dcData.groupId
    DisconnectedPlayers[oldSrc] = nil
    if citizenId then DisconnectedByCitizenId[citizenId] = nil end

    BroadcastToGroup(dcData.groupId, 'vrf_groups:client:memberRejoined', {
        playerId = src
    })

    SyncGroupState(dcData.groupId)
    NotifyPlayer(src, 'You have rejoined your group', 'success')
end)

CreateThread(function()
    while true do
        Wait(Config.CleanupInterval * 1000)
        RemoveExpiredInvites()
        
        local currentTime = os.time()
        for playerId, cooldown in pairs(InviteCooldowns) do
            if currentTime > cooldown then
                InviteCooldowns[playerId] = nil
            end
        end
    end
end)

exports('GetGroups', function()
    return Groups
end)

exports('GetPlayerGroup', function(src)
    return PlayerGroups[src]
end)

exports('GetGroupData', function(groupId)
    return Groups[groupId]
end)

exports('GetPendingInvites', function()
    return PendingInvites
end)
