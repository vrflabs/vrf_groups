local isOpen = false

function OpenGroupUI()
    if isOpen then return end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open' })

    if GroupState.GroupData then
        SendNUIMessage({
            action = 'syncState',
            data = { group = GroupState.GroupData, myServerId = GetPlayerServerId(PlayerId()) }
        })
    end

    if GroupState.Group then
        RequestGroupSync()
    end

    RequestAllGroups()

    SendNUIMessage({ action = 'clearInvites' })
    for _, invite in pairs(GroupState.PendingInvites) do
        SendNUIMessage({
            action = 'inviteReceived',
            data = {
                id = invite.inviteId,
                inviteId = invite.inviteId,
                groupId = invite.groupId,
                inviterId = invite.inviterId,
                inviterName = invite.inviterName,
                groupName = invite.groupName,
                expiresIn = invite.expiresIn
            }
        })
    end
end

function CloseGroupUI()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

function RequestGroupSync()
    if GroupState.Group then
        TriggerServerEvent('vrf_groups:server:requestSync', GroupState.Group)
    end
end

function RequestAllGroups()
    TriggerServerEvent('vrf_groups:server:getAllGroups')
end

exports('OpenGroupUI', function()
    OpenGroupUI()
end)

exports('CloseGroupUI', function()
    CloseGroupUI()
end)

RegisterCommand('vgroups', function()
    if isOpen then
        CloseGroupUI()
    else
        OpenGroupUI()
    end
end, false)

RegisterCommand('vcreategroup', function()
    OpenGroupUI()
    Wait(100)
    TriggerEvent('vrf_groups:client:showCreateModal')
end, false)

--RegisterKeyMapping('groups', 'Open Group Menu', 'keyboard', 'F6')

RegisterNUICallback('close', function(_, cb)
    CloseGroupUI()
    cb({ success = true })
end)

RegisterNUICallback('createGroup', function(data, cb)
    TriggerServerEvent('vrf_groups:server:createGroup', data)
    cb({ success = true })
end)

RegisterNUICallback('invitePlayer', function(data, cb)
    TriggerServerEvent('vrf_groups:server:invitePlayer', data.targetId, data.groupId)
    cb({ success = true })
end)

RegisterNUICallback('acceptInvite', function(data, cb)
    TriggerServerEvent('vrf_groups:server:acceptInvite', data.inviteId)
    cb({ success = true })
end)

RegisterNUICallback('declineInvite', function(data, cb)
    TriggerServerEvent('vrf_groups:server:declineInvite', data.inviteId)
    cb({ success = true })
end)

RegisterNUICallback('joinGroup', function(data, cb)
    TriggerServerEvent('vrf_groups:server:joinGroup', data.groupId, data.password)
    cb({ success = true })
end)

RegisterNUICallback('leaveGroup', function(data, cb)
    TriggerServerEvent('vrf_groups:server:leaveGroup', data.groupId)
    cb({ success = true })
end)

RegisterNUICallback('kickMember', function(data, cb)
    TriggerServerEvent('vrf_groups:server:kickMember', data.targetId, data.groupId)
    cb({ success = true })
end)

RegisterNUICallback('setGroupLock', function(data, cb)
    TriggerServerEvent('vrf_groups:server:setGroupLocked', data.groupId, data.locked, data.password)
    cb({ success = true })
end)


RegisterNUICallback('destroyGroup', function(data, cb)
    TriggerServerEvent('vrf_groups:server:destroyGroup', data.groupId)
    cb({ success = true })
end)

RegisterNUICallback('transferLeadership', function(data, cb)
    TriggerServerEvent('vrf_groups:server:transferLeadership', data.groupId, data.targetId)
    cb({ success = true })
end)

RegisterNUICallback('getAllGroups', function(_, cb)
    TriggerServerEvent('vrf_groups:server:getAllGroups')
    cb({ success = true })
end)

RegisterNUICallback('getAdminStats', function(_, cb)
    TriggerServerEvent('vrf_groups:server:getAdminStats')
    cb({ success = true })
end)

RegisterNUICallback('adminDestroyGroup', function(data, cb)
    TriggerServerEvent('vrf_groups:server:adminDestroyGroup', data.groupId)
    cb({ success = true })
end)

CreateThread(function()
    while true do
        Wait(1000)
        if isOpen and GroupState.Group then
            RequestGroupSync()
        end
    end
end)
