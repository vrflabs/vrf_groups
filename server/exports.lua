exports('CreateGroup', function(src, options)
    return CreateGroup(src, options)
end)

exports('InvitePlayer', function(src, targetId, groupId)
    return InvitePlayer(src, targetId, groupId)
end)

exports('AcceptInvite', function(src, inviteId)
    return AcceptInvite(src, inviteId)
end)

exports('DeclineInvite', function(src, inviteId)
    return DeclineInvite(src, inviteId)
end)

exports('JoinGroup', function(src, groupId, password)
    return JoinGroup(src, groupId, password)
end)

exports('LeaveGroup', function(src, groupId)
    return LeaveGroup(src, groupId)
end)

exports('KickMember', function(src, targetId, groupId)
    return KickMember(src, targetId, groupId)
end)

exports('SetGroupLocked', function(src, groupId, locked, password)
    return SetGroupLocked(src, groupId, locked, password)
end)

exports('StartMission', function(src, groupId, missionId, missionData)
    return StartMission(src, groupId, missionId, missionData)
end)

exports('UpdateMissionProgress', function(src, groupId, progress, objectiveData)
    return UpdateMissionProgress(src, groupId, progress, objectiveData)
end)

exports('CompleteMission', function(src, groupId, success, rewards)
    return CompleteMission(src, groupId, success, rewards)
end)

exports('FailMission', function(src, groupId, reason)
    return FailMission(src, groupId, reason)
end)

exports('DestroyGroup', function(src, groupId)
    return DestroyGroup(src, groupId)
end)

exports('TransferLeadership', function(src, groupId, targetId)
    return TransferLeadershipExport(src, groupId, targetId)
end)

exports('GetGroupMembers', function(groupId)
    local group = Groups[groupId]
    if not group then return nil end
    return group.members, group.memberData
end)

exports('GetGroupLeader', function(groupId)
    local group = Groups[groupId]
    if not group then return nil end
    return group.leader
end)

exports('IsGroupLeader', function(src, groupId)
    local group = Groups[groupId]
    if not group then return false end
    return group.leader == src
end)

exports('IsPlayerInGroup', function(src, groupId)
    local group = Groups[groupId]
    if not group then return false end
    return group.memberData[tostring(src)] ~= nil
end)

exports('GetGroupState', function(groupId)
    local group = Groups[groupId]
    if not group then return nil end
    return group.state
end)

exports('GetMissionData', function(groupId)
    local group = Groups[groupId]
    if not group then return nil end
    return group.missionData
end)

exports('SetMissionData', function(groupId, key, value)
    local group = Groups[groupId]
    if not group then return false, 'group_not_found' end
    
    if group.missionData then
        group.missionData.customData = group.missionData.customData or {}
        group.missionData.customData[key] = value
        return true
    end
    
    return false, 'no_mission_active'
end)

exports('GetAllGroups', function()
    local result = {}
    for groupId, group in pairs(Groups) do
        result[groupId] = {
            id = group.id,
            leader = group.leader,
            memberCount = #group.members,
            state = group.state,
            locked = group.locked,
            missionId = group.missionData and group.missionData.missionId or nil
        }
    end
    return result
end)

exports('GetPlayerPendingInvites', function(src)
    local invites = {}
    for inviteId, invite in pairs(PendingInvites) do
        if invite.targetId == src then
            invites[inviteId] = {
                id = inviteId,
                groupId = invite.groupId,
                inviterId = invite.inviter,
                inviterName = invite.inviterName,
                expiresAt = invite.expiresAt
            }
        end
    end
    return invites
end)

exports('ForceRemovePlayer', function(targetId, reason)
    local groupId = PlayerGroups[targetId]
    if not groupId then return false, 'not_in_group' end
    
    local group = Groups[groupId]
    if not group then return false, 'group_not_found' end
    
    local memberIndex = nil
    for i, memberId in ipairs(group.members) do
        if memberId == targetId then
            memberIndex = i
            break
        end
    end
    
    if memberIndex then
        table.remove(group.members, memberIndex)
    end
    
    group.memberData[tostring(targetId)] = nil
    PlayerGroups[targetId] = nil
    
    TriggerClientEvent('vrf_groups:client:forceRemoved', targetId, {
        groupId = groupId,
        reason = reason or 'force_removed'
    })
    
    BroadcastToGroup(groupId, 'vrf_groups:client:memberRemoved', {
        playerId = targetId,
        reason = reason or 'force_removed'
    })
    
    SyncGroupState(groupId)
    
    return true
end)

exports('ForceDestroyGroup', function(groupId, reason)
    local group = Groups[groupId]
    if not group then return false, 'group_not_found' end
    
    BroadcastToGroup(groupId, 'vrf_groups:client:groupDestroyed', {
        reason = reason or 'force_destroyed'
    })
    
    for _, memberId in ipairs(group.members) do
        PlayerGroups[memberId] = nil
    end
    
    Groups[groupId] = nil
    
    return true
end)

exports('SetGroupMaxMembers', function(src, groupId, maxMembers)
    local group = Groups[groupId]
    if not group then return false, 'group_not_found' end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if maxMembers < #group.members then
        return false, 'cannot_reduce_below_current'
    end
    
    group.maxMembers = maxMembers
    SyncGroupState(groupId)
    
    return true
end)

exports('BroadcastToGroup', function(groupId, eventName, data)
    return BroadcastToGroup(groupId, eventName, data)
end)

exports('SyncGroupState', function(groupId)
    return SyncGroupState(groupId)
end)

RegisterNetEvent('vrf_groups:server:createGroup', function(options)
    local src = source
    local success, result = CreateGroup(src, options)
    
    TriggerClientEvent('vrf_groups:client:createGroupResponse', src, {
        success = success,
        result = result
    })
end)

RegisterNetEvent('vrf_groups:server:invitePlayer', function(targetId, groupId)
    local src = source
    local success, result = InvitePlayer(src, targetId, groupId)
    
    TriggerClientEvent('vrf_groups:client:inviteResponse', src, {
        success = success,
        result = result,
        targetId = targetId
    })
end)

RegisterNetEvent('vrf_groups:server:acceptInvite', function(inviteId)
    local src = source
    local success, result = AcceptInvite(src, inviteId)
    
    TriggerClientEvent('vrf_groups:client:acceptInviteResponse', src, {
        success = success,
        result = result,
        inviteId = inviteId
    })
end)

RegisterNetEvent('vrf_groups:server:declineInvite', function(inviteId)
    local src = source
    local success, result = DeclineInvite(src, inviteId)
    
    TriggerClientEvent('vrf_groups:client:declineInviteResponse', src, {
        success = success,
        result = result,
        inviteId = inviteId
    })
end)

RegisterNetEvent('vrf_groups:server:joinGroup', function(groupId, password)
    local src = source
    local success, result = JoinGroup(src, groupId, password)
    
    TriggerClientEvent('vrf_groups:client:joinGroupResponse', src, {
        success = success,
        result = result,
        groupId = groupId
    })
end)

RegisterNetEvent('vrf_groups:server:leaveGroup', function(groupId)
    local src = source
    local success, result = LeaveGroup(src, groupId)
    
    TriggerClientEvent('vrf_groups:client:leaveGroupResponse', src, {
        success = success,
        result = result,
        groupId = groupId
    })
end)

RegisterNetEvent('vrf_groups:server:kickMember', function(targetId, groupId)
    local src = source
    local success, result = KickMember(src, targetId, groupId)
    
    TriggerClientEvent('vrf_groups:client:kickResponse', src, {
        success = success,
        result = result,
        targetId = targetId
    })
end)

RegisterNetEvent('vrf_groups:server:setGroupLocked', function(groupId, locked, password)
    local src = source
    local success, result = SetGroupLocked(src, groupId, locked, password)
    
    TriggerClientEvent('vrf_groups:client:lockResponse', src, {
        success = success,
        result = result,
        groupId = groupId
    })
end)


RegisterNetEvent('vrf_groups:server:startMission', function(groupId, missionId, missionData)
    local src = source
    local success, result = StartMission(src, groupId, missionId, missionData)
    TriggerClientEvent('vrf_groups:client:startMissionResponse', src, {
        success = success,
        result  = result,
        groupId = groupId
    })
end)

RegisterNetEvent('vrf_groups:server:updateMissionProgress', function(groupId, progress, objectiveData)
    local src = source
    UpdateMissionProgress(src, groupId, progress, objectiveData)
end)

RegisterNetEvent('vrf_groups:server:completeMission', function(groupId, success, rewards)
    local src = source
    local ok, result = CompleteMission(src, groupId, success, rewards)
    TriggerClientEvent('vrf_groups:client:completeMissionResponse', src, {
        success = ok,
        result  = result,
        groupId = groupId
    })
end)

RegisterNetEvent('vrf_groups:server:failMission', function(groupId, reason)
    local src = source
    FailMission(src, groupId, reason)
end)

RegisterNetEvent('vrf_groups:server:destroyGroup', function(groupId)
    local src = source
    local success, result = DestroyGroup(src, groupId)
    
    TriggerClientEvent('vrf_groups:client:destroyGroupResponse', src, {
        success = success,
        result = result,
        groupId = groupId
    })
end)

RegisterNetEvent('vrf_groups:server:transferLeadership', function(groupId, targetId)
    local src = source
    local success, result = TransferLeadershipExport(src, groupId, targetId)
    
    TriggerClientEvent('vrf_groups:client:transferLeadershipResponse', src, {
        success = success,
        result = result,
        targetId = targetId
    })
end)

RegisterNetEvent('vrf_groups:server:requestSync', function(groupId)
    local src = source
    SyncGroupState(groupId)
end)

local TotalGroupsCreated = 0

CreateThread(function()
    while true do
        Wait(60000)
        TotalGroupsCreated = 0
        for _ in pairs(Groups) do
            TotalGroupsCreated = TotalGroupsCreated + 1
        end
    end
end)

RegisterNetEvent('vrf_groups:server:getAllGroups', function()
    local src = source
    local groupsList = {}
    
    for groupId, group in pairs(Groups) do
        table.insert(groupsList, {
            id = group.id,
            leader = group.leader,
            memberCount = #group.members,
            state = group.state,
            locked = group.locked,
            missionId = group.missionData and group.missionData.missionId or nil
        })
    end
    
    TriggerClientEvent('vrf_groups:client:receiveAllGroups', src, groupsList)
end)

RegisterNetEvent('vrf_groups:server:getAdminStats', function()
    local src = source
    
    local isAllowed = IsPlayerAceAllowed(src, 'vrf_groups.admin')
    if not isAllowed then
        TriggerClientEvent('vrf_groups:client:notify', src, 'You do not have admin permissions', 'error')
        return
    end
    
    local activeGroups = 0
    local totalPlayers = 0
    local groupsList = {}
    
    for groupId, group in pairs(Groups) do
        activeGroups = activeGroups + 1
        totalPlayers = totalPlayers + #group.members
        
        table.insert(groupsList, {
            id = group.id,
            leader = group.leader,
            memberCount = #group.members,
            state = group.state
        })
    end
    
    local pendingCount = 0
    for _ in pairs(PendingInvites) do
        pendingCount = pendingCount + 1
    end
    
    local stats = {
        totalGroups = TotalGroupsCreated,
        activeGroups = activeGroups,
        totalPlayers = totalPlayers,
        pendingInvites = pendingCount,
        groups = groupsList
    }
    
    TriggerClientEvent('vrf_groups:client:receiveAdminStats', src, stats)
end)

RegisterNetEvent('vrf_groups:server:adminDestroyGroup', function(groupId)
    local src = source
    
    local isAllowed = IsPlayerAceAllowed(src, 'vrf_groups.admin')
    if not isAllowed then
        TriggerClientEvent('vrf_groups:client:notify', src, 'You do not have admin permissions', 'error')
        return
    end
    
    local group = Groups[groupId]
    if not group then
        TriggerClientEvent('vrf_groups:client:notify', src, 'Group not found', 'error')
        return
    end
    
    BroadcastToGroup(groupId, 'vrf_groups:client:groupDestroyed', {
        reason = 'admin_destroyed'
    })
    
    for _, memberId in ipairs(group.members) do
        PlayerGroups[memberId] = nil
    end
    
    Groups[groupId] = nil
    
    TriggerClientEvent('vrf_groups:client:notify', src, 'Group destroyed successfully', 'success')
end)
