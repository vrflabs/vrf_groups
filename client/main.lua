GroupState = {
    Group = nil,
    GroupData = nil,
    PendingInvites = {}
}

local function Notify(message, notifyType)
    if GetResourceState('ox_lib') == 'started' then
        lib.notify({
            title = 'Groups',
            description = message,
            type = notifyType or 'info',
            duration = Config.NotifyDuration
        })
    else
        BeginTextCommandThefeedPost('STRING')
        AddTextComponentSubstringPlayerName(('[Groups] ' .. (message or '')))
        EndTextCommandThefeedPostTicker(false, false)
    end
end

local function UpdateLocalGroupState(data)
    GroupState.Group = data.groupId
    GroupState.GroupData = data
end

local function ClearLocalGroupState()
    GroupState.Group = nil
    GroupState.GroupData = nil
end

RegisterNetEvent('vrf_groups:client:notify', function(message, notifyType)
    Notify(message, notifyType)
end)

RegisterNetEvent('vrf_groups:client:syncState', function(data)
    UpdateLocalGroupState(data)
    TriggerEvent('vrf_groups:client:groupUpdated', data)
    SendNUIMessage({
        action = 'syncState',
        data = { group = data, myServerId = GetPlayerServerId(PlayerId()) }
    })
end)

RegisterNetEvent('vrf_groups:client:groupCreated', function(data)
    UpdateLocalGroupState(data)
    Notify('Group created successfully', 'success')
    TriggerEvent('vrf_groups:client:onGroupCreated', data)
    -- data.group is the actual group object; data.groupId is the ID
    local groupObj = data.group or data
    SendNUIMessage({
        action = 'syncState',
        data = { group = groupObj, myServerId = GetPlayerServerId(PlayerId()) }
    })
end)

RegisterNetEvent('vrf_groups:client:inviteReceived', function(data)
    GroupState.PendingInvites[data.inviteId] = data
    Notify(('You have been invited to join %s by %s'):format(data.groupName, data.inviterName), 'info')
    TriggerEvent('vrf_groups:client:onInviteReceived', data)
    SendNUIMessage({
        action = 'inviteReceived',
        data = {
            id = data.inviteId,
            inviteId = data.inviteId,
            groupId = data.groupId,
            inviterId = data.inviterId,
            inviterName = data.inviterName,
            groupName = data.groupName,
            expiresIn = data.expiresIn
        }
    })
end)

RegisterNetEvent('vrf_groups:client:inviteExpired', function(inviteId)
    if GroupState.PendingInvites[inviteId] then
        Notify('Your group invite has expired', 'warning')
        GroupState.PendingInvites[inviteId] = nil
        SendNUIMessage({ action = 'inviteExpired', data = { inviteId = inviteId } })
    end
end)

RegisterNetEvent('vrf_groups:client:inviteDeclined', function(data)
    Notify(('%s declined your group invite'):format(data.targetName), 'info')
end)

RegisterNetEvent('vrf_groups:client:memberJoined', function(data)
    Notify(('%s joined the group'):format(data.playerName), 'success')
    TriggerEvent('vrf_groups:client:onMemberJoined', data)
end)

RegisterNetEvent('vrf_groups:client:memberLeft', function(data)
    Notify(('%s left the group'):format(data.playerName), 'info')
    TriggerEvent('vrf_groups:client:onMemberLeft', data)
end)

RegisterNetEvent('vrf_groups:client:memberKicked', function(data)
    Notify(('%s was kicked from the group'):format(data.playerName), 'warning')
    TriggerEvent('vrf_groups:client:onMemberKicked', data)
end)

RegisterNetEvent('vrf_groups:client:memberDisconnected', function(data)
    Notify(('A group member disconnected. They have %d minutes to rejoin.'):format(math.floor(data.rejoinWindow / 60)), 'warning')
    TriggerEvent('vrf_groups:client:onMemberDisconnected', data)
end)

RegisterNetEvent('vrf_groups:client:memberRejoined', function(data)
    Notify('A group member has rejoined', 'success')
    TriggerEvent('vrf_groups:client:onMemberRejoined', data)
end)

RegisterNetEvent('vrf_groups:client:memberRemoved', function(data)
    TriggerEvent('vrf_groups:client:onMemberRemoved', data)
end)

RegisterNetEvent('vrf_groups:client:kicked', function(data)
    ClearLocalGroupState()
    Notify('You have been kicked from the group', 'error')
    TriggerEvent('vrf_groups:client:onKicked', data)
    SendNUIMessage({ action = 'kicked', data = {} })
end)

RegisterNetEvent('vrf_groups:client:forceRemoved', function(data)
    ClearLocalGroupState()
    Notify('You have been removed from the group', 'warning')
    TriggerEvent('vrf_groups:client:onForceRemoved', data)
    SendNUIMessage({ action = 'kicked', data = {} })
end)

RegisterNetEvent('vrf_groups:client:leaderChanged', function(data)
    local name = 'Unknown'
    if GroupState.GroupData and GroupState.GroupData.memberData then
        local mData = GroupState.GroupData.memberData[tostring(data.newLeader)]
        if mData then name = mData.name end
    end
    Notify(('Leadership transferred to %s'):format(name), 'info')
    TriggerEvent('vrf_groups:client:onLeaderChanged', data)
end)

RegisterNetEvent('vrf_groups:client:missionStarted', function(data)
    Notify(('Mission started: %s'):format(data.missionId), 'success')
    TriggerEvent('vrf_groups:client:onMissionStarted', data)
end)

RegisterNetEvent('vrf_groups:client:missionProgress', function(data)
    TriggerEvent('vrf_groups:client:onMissionProgress', data)
end)

RegisterNetEvent('vrf_groups:client:missionCompleted', function(data)
    if data.success then
        Notify('Mission completed successfully!', 'success')
    else
        Notify('Mission completed', 'info')
    end
    TriggerEvent('vrf_groups:client:onMissionCompleted', data)
end)

RegisterNetEvent('vrf_groups:client:missionFailed', function(data)
    Notify(('Mission failed: %s'):format(data.reason), 'error')
    TriggerEvent('vrf_groups:client:onMissionFailed', data)
end)

RegisterNetEvent('vrf_groups:client:groupDestroyed', function(data)
    ClearLocalGroupState()
    Notify('The group has been disbanded', 'warning')
    TriggerEvent('vrf_groups:client:onGroupDestroyed', data)
    SendNUIMessage({ action = 'groupDestroyed', data = {} })
end)

RegisterNetEvent('vrf_groups:client:createGroupResponse', function(data)
    TriggerEvent('vrf_groups:client:onCreateGroupResponse', data)
end)

RegisterNetEvent('vrf_groups:client:inviteResponse', function(data)
    if data.success then
        Notify('Invite sent successfully', 'success')
    else
        Notify(('Failed to send invite: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onInviteResponse', data)
end)

RegisterNetEvent('vrf_groups:client:acceptInviteResponse', function(data)
    if data.success then
        GroupState.PendingInvites[data.inviteId] = nil
        Notify('You have joined the group', 'success')
    else
        Notify(('Failed to join group: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onAcceptInviteResponse', data)
end)

RegisterNetEvent('vrf_groups:client:declineInviteResponse', function(data)
    if data.success then
        GroupState.PendingInvites[data.inviteId] = nil
        Notify('Invite declined', 'info')
    end
    TriggerEvent('vrf_groups:client:onDeclineInviteResponse', data)
end)

RegisterNetEvent('vrf_groups:client:joinGroupResponse', function(data)
    if not data.success then
        Notify(('Failed to join group: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onJoinGroupResponse', data)
end)

RegisterNetEvent('vrf_groups:client:leaveGroupResponse', function(data)
    if data.success then
        ClearLocalGroupState()
        Notify('You have left the group', 'info')
    else
        Notify(('Failed to leave group: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onLeaveGroupResponse', data)
end)

RegisterNetEvent('vrf_groups:client:kickResponse', function(data)
    if not data.success then
        Notify(('Failed to kick member: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onKickResponse', data)
end)

RegisterNetEvent('vrf_groups:client:lockResponse', function(data)
    if data.success then
        Notify('Group lock settings updated', 'success')
    else
        Notify(('Failed to update lock settings: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onLockResponse', data)
end)

RegisterNetEvent('vrf_groups:client:startMissionResponse', function(data)
    if not data.success then
        Notify(('Failed to start mission: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onStartMissionResponse', data)
end)

RegisterNetEvent('vrf_groups:client:completeMissionResponse', function(data)
    TriggerEvent('vrf_groups:client:onCompleteMissionResponse', data)
end)

RegisterNetEvent('vrf_groups:client:destroyGroupResponse', function(data)
    if data.success then
        ClearLocalGroupState()
        Notify('Group has been disbanded', 'info')
    else
        Notify(('Failed to destroy group: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onDestroyGroupResponse', data)
end)

RegisterNetEvent('vrf_groups:client:transferLeadershipResponse', function(data)
    if data.success then
        Notify('Leadership transferred successfully', 'success')
    else
        Notify(('Failed to transfer leadership: %s'):format(data.result), 'error')
    end
    TriggerEvent('vrf_groups:client:onTransferLeadershipResponse', data)
end)

exports('GetGroup', function()
    return GroupState.Group
end)

exports('GetGroupData', function()
    return GroupState.GroupData
end)

exports('IsInGroup', function()
    return GroupState.Group ~= nil
end)

exports('IsGroupLeader', function()
    if not GroupState.GroupData then return false end
    return GroupState.GroupData.leader == GetPlayerServerId(PlayerId())
end)

exports('GetPendingInvites', function()
    return GroupState.PendingInvites
end)

exports('GetMissionData', function()
    if not GroupState.GroupData then return nil end
    return GroupState.GroupData.missionData
end)

exports('GetGroupMembers', function()
    if not GroupState.GroupData then return nil end
    return GroupState.GroupData.members, GroupState.GroupData.memberData
end)

exports('CreateGroup', function(options)
    TriggerServerEvent('vrf_groups:server:createGroup', options)
end)

exports('InvitePlayer', function(targetServerId, groupId)
    TriggerServerEvent('vrf_groups:server:invitePlayer', targetServerId, groupId)
end)

exports('AcceptInvite', function(inviteId)
    TriggerServerEvent('vrf_groups:server:acceptInvite', inviteId)
end)

exports('DeclineInvite', function(inviteId)
    TriggerServerEvent('vrf_groups:server:declineInvite', inviteId)
end)

exports('JoinGroup', function(groupId, password)
    TriggerServerEvent('vrf_groups:server:joinGroup', groupId, password)
end)

exports('LeaveGroup', function(groupId)
    TriggerServerEvent('vrf_groups:server:leaveGroup', groupId)
end)

exports('KickMember', function(targetServerId, groupId)
    TriggerServerEvent('vrf_groups:server:kickMember', targetServerId, groupId)
end)

exports('SetGroupLocked', function(groupId, locked, password)
    TriggerServerEvent('vrf_groups:server:setGroupLocked', groupId, locked, password)
end)

exports('StartMission', function(groupId, missionId, missionData)
    TriggerServerEvent('vrf_groups:server:startMission', groupId, missionId, missionData)
end)

exports('UpdateMissionProgress', function(groupId, progress, objectiveData)
    TriggerServerEvent('vrf_groups:server:updateMissionProgress', groupId, progress, objectiveData)
end)

exports('CompleteMission', function(groupId, success, rewards)
    TriggerServerEvent('vrf_groups:server:completeMission', groupId, success, rewards)
end)

exports('FailMission', function(groupId, reason)
    TriggerServerEvent('vrf_groups:server:failMission', groupId, reason)
end)

exports('DestroyGroup', function(groupId)
    TriggerServerEvent('vrf_groups:server:destroyGroup', groupId)
end)

exports('TransferLeadership', function(groupId, targetServerId)
    TriggerServerEvent('vrf_groups:server:transferLeadership', groupId, targetServerId)
end)

exports('RequestSync', function(groupId)
    TriggerServerEvent('vrf_groups:server:requestSync', groupId)
end)

RegisterNetEvent('vrf_groups:client:receiveAllGroups', function(groupsList)
    SendNUIMessage({
        action = 'receiveAllGroups',
        data = { groups = groupsList }
    })
end)

RegisterNetEvent('vrf_groups:client:receiveAdminStats', function(stats)
    SendNUIMessage({
        action = 'receiveAdminStats',
        data = stats
    })
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end

    GroupState.Group = nil
    GroupState.GroupData = nil
    GroupState.PendingInvites = {}


    CreateThread(function()
        Wait(1500)
        TriggerServerEvent('vrf_groups:server:playerLoaded')
    end)
end)

RegisterNetEvent('qbx_core:client:OnPlayerLoaded', function()
    TriggerServerEvent('vrf_groups:server:playerLoaded')
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    TriggerServerEvent('vrf_groups:server:playerLoaded')
end)

RegisterNetEvent('esx:playerLoaded', function()
    TriggerServerEvent('vrf_groups:server:playerLoaded')
end)

RegisterNetEvent('ESX:PlayerLoaded', function()
    TriggerServerEvent('vrf_groups:server:playerLoaded')
end)
