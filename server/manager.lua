function CreateGroup(src, options)
    if PlayerGroups[src] then
        return false, 'already_in_group'
    end
    
    local activeGroups = 0
    for _, g in pairs(Groups) do
        if g.leader == src or (g.memberData and g.memberData[tostring(src)]) then
            activeGroups = activeGroups + 1
        end
    end
    
    if activeGroups >= Config.MaxGroupsPerPlayer then
        return false, 'max_groups_reached'
    end
    
    options = options or {}
    
    local groupId = GenerateGroupId()
    local currentTime = os.time()
    
    local group = {
        id = groupId,
        name = GetCharacterName(src),
        leader = src,
        members = {src},
        memberData = {
            [tostring(src)] = {
                id = src,
                name = GetCharacterName(src),
                isLeader = true,
                joinOrder = 1,
                joinedAt = currentTime
            }
        },
        state = Config.GroupStates.CREATED,
        locked = options.locked or false,
        password = options.password or nil,
        maxMembers = options.maxMembers or Config.MaxMembers,
        missionData = {
            missionId = nil,
            progress = 0,
            objectives = {},
            startedAt = nil,
            completedAt = nil,
            failed = false,
            failReason = nil
        },
        createdAt = currentTime,
        createdBy = src,
        settings = options.settings or {}
    }
    
    Groups[groupId] = group
    PlayerGroups[src] = groupId
    
    TriggerClientEvent('vrf_groups:client:groupCreated', src, {
        groupId = groupId,
        group = group
    })
    
    SyncGroupState(groupId)
    
    return true, groupId
end

function InvitePlayer(src, targetId, groupId)
    if not Groups[groupId] then
        return false, 'group_not_found'
    end
    
    local group = Groups[groupId]
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if PlayerGroups[targetId] then
        return false, 'player_in_group'
    end
    
    if #group.members >= group.maxMembers then
        return false, 'group_full'
    end
    
    local currentTime = os.time()
    if InviteCooldowns[src] and currentTime < InviteCooldowns[src] then
        return false, 'cooldown_active'
    end
    
    local playerInvites = 0
    for _, invite in pairs(PendingInvites) do
        if invite.inviter == src then
            playerInvites = playerInvites + 1
        end
    end
    
    if playerInvites >= Config.MaxInvitesPerPlayer then
        return false, 'max_invites_reached'
    end
    
    for _, invite in pairs(PendingInvites) do
        if invite.targetId == targetId and invite.groupId == groupId then
            return false, 'invite_pending'
        end
    end
    
    local inviteId = ('invite_%d_%d'):format(targetId, os.time())
    
    PendingInvites[inviteId] = {
        id = inviteId,
        groupId = groupId,
        inviter = src,
        inviterName = GetCharacterName(src),
        targetId = targetId,
        targetName = GetCharacterName(targetId),
        createdAt = currentTime,
        expiresAt = currentTime + 60
    }
    
    InviteCooldowns[src] = currentTime + Config.InviteCooldown
    
    TriggerClientEvent('vrf_groups:client:inviteReceived', targetId, {
        inviteId = inviteId,
        groupId = groupId,
        inviterId = src,
        inviterName = GetCharacterName(src),
        groupName = ('Group %s'):format(groupId),
        expiresIn = 60
    })
    
    return true, inviteId
end

function AcceptInvite(src, inviteId)
    local invite = PendingInvites[inviteId]
    
    if not invite then
        return false, 'invite_not_found'
    end
    
    if invite.targetId ~= src then
        return false, 'not_your_invite'
    end
    
    if os.time() > invite.expiresAt then
        PendingInvites[inviteId] = nil
        return false, 'invite_expired'
    end
    
    local group = Groups[invite.groupId]
    if not group then
        PendingInvites[inviteId] = nil
        return false, 'group_not_found'
    end
    
    if PlayerGroups[src] then
        return false, 'already_in_group'
    end
    
    if #group.members >= group.maxMembers then
        PendingInvites[inviteId] = nil
        return false, 'group_full'
    end
    
    local currentTime = os.time()
    
    table.insert(group.members, src)
    group.memberData[tostring(src)] = {
        id = src,
        name = GetCharacterName(src),
        isLeader = false,
        joinOrder = #group.members,
        joinedAt = currentTime
    }

    PlayerGroups[src] = invite.groupId
    PendingInvites[inviteId] = nil

    if group.state == Config.GroupStates.CREATED then
        group.state = Config.GroupStates.INVITING
    end

    BroadcastToGroup(invite.groupId, 'vrf_groups:client:memberJoined', {
        playerId = src,
        playerName = GetCharacterName(src)
    })
    
    SyncGroupState(invite.groupId)
    
    return true
end

function DeclineInvite(src, inviteId)
    local invite = PendingInvites[inviteId]
    
    if not invite then
        return false, 'invite_not_found'
    end
    
    if invite.targetId ~= src then
        return false, 'not_your_invite'
    end
    
    PendingInvites[inviteId] = nil
    
    TriggerClientEvent('vrf_groups:client:inviteDeclined', invite.inviter, {
        targetId = src,
        targetName = GetCharacterName(src)
    })
    
    return true
end

function JoinGroup(src, groupId, password)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if PlayerGroups[src] then
        return false, 'already_in_group'
    end
    
    if #group.members >= group.maxMembers then
        return false, 'group_full'
    end
    
    if group.locked then
        if not password then
            return false, 'password_required'
        end
        
        if password ~= group.password then
            return false, 'incorrect_password'
        end
    end
    
    if group.state ~= Config.GroupStates.CREATED and 
       group.state ~= Config.GroupStates.INVITING then
        return false, 'group_not_accepting'
    end
    
    local currentTime = os.time()
    
    table.insert(group.members, src)
    group.memberData[tostring(src)] = {
        id = src,
        name = GetCharacterName(src),
        isLeader = false,
        joinOrder = #group.members,
        joinedAt = currentTime
    }

    PlayerGroups[src] = groupId

    BroadcastToGroup(groupId, 'vrf_groups:client:memberJoined', {
        playerId = src,
        playerName = GetCharacterName(src)
    })
    
    SyncGroupState(groupId)
    
    return true
end

function LeaveGroup(src, groupId)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if not group.memberData[tostring(src)] then
        return false, 'not_in_group'
    end
    
    if group.state == Config.GroupStates.IN_PROGRESS then
        return false, 'mission_in_progress'
    end
    
    if group.leader == src then
        local newLeader = FindNextLeader(groupId, src)
        
        if newLeader then
            TransferLeadership(groupId, newLeader)
        end
    end
    
    local memberIndex = nil
    for i, memberId in ipairs(group.members) do
        if memberId == src then
            memberIndex = i
            break
        end
    end
    
    if memberIndex then
        table.remove(group.members, memberIndex)
    end
    
    group.memberData[tostring(src)] = nil
    PlayerGroups[src] = nil
    
    BroadcastToGroup(groupId, 'vrf_groups:client:memberLeft', {
        playerId = src,
        playerName = GetCharacterName(src)
    })
    
    if #group.members == 0 then
        Groups[groupId] = nil
    else
        SyncGroupState(groupId)
    end
    
    return true
end

function KickMember(src, targetId, groupId)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if not group.memberData[tostring(targetId)] then
        return false, 'not_in_group'
    end
    
    if targetId == src then
        return false, 'cannot_kick_self'
    end
    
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
    
    TriggerClientEvent('vrf_groups:client:kicked', targetId, {
        groupId = groupId,
        reason = 'kicked_by_leader'
    })
    
    BroadcastToGroup(groupId, 'vrf_groups:client:memberKicked', {
        playerId = targetId,
        playerName = GetCharacterName(targetId)
    })
    
    SyncGroupState(groupId)
    
    return true
end

function SetGroupLocked(src, groupId, locked, password)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    group.locked = locked
    
    if password then
        group.password = password
    end
    
    SyncGroupState(groupId)
    
    return true
end

function StartMission(src, groupId, missionId, missionData)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if group.state == Config.GroupStates.IN_PROGRESS then
        return false, 'mission_already_in_progress'
    end
    
    if #group.members < 1 then
        return false, 'not_enough_members'
    end
    
    group.state = Config.GroupStates.IN_PROGRESS
    group.missionData = {
        missionId = missionId,
        progress = 0,
        objectives = missionData and missionData.objectives or {},
        startedAt = os.time(),
        completedAt = nil,
        failed = false,
        failReason = nil,
        customData = missionData and missionData.customData or {}
    }
    
    BroadcastToGroup(groupId, 'vrf_groups:client:missionStarted', {
        missionId = missionId,
        missionData = group.missionData
    })
    
    SyncGroupState(groupId)
    
    return true
end

function UpdateMissionProgress(src, groupId, progress, objectiveData)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if not group.memberData[tostring(src)] then
        return false, 'not_in_group'
    end
    
    if group.state ~= Config.GroupStates.IN_PROGRESS then
        return false, 'no_mission_active'
    end
    
    group.missionData.progress = progress or group.missionData.progress
    
    if objectiveData then
        for key, value in pairs(objectiveData) do
            group.missionData.objectives[key] = value
        end
    end
    
    BroadcastToGroup(groupId, 'vrf_groups:client:missionProgress', {
        progress = group.missionData.progress,
        objectives = group.missionData.objectives
    })
    
    SyncGroupState(groupId)
    
    return true
end

function CompleteMission(src, groupId, success, rewards)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if group.state ~= Config.GroupStates.IN_PROGRESS then
        return false, 'no_mission_active'
    end
    
    group.state = Config.GroupStates.FINISHED
    group.missionData.completedAt = os.time()
    group.missionData.failed = not success
    
    BroadcastToGroup(groupId, 'vrf_groups:client:missionCompleted', {
        success = success,
        rewards = rewards or {},
        missionData = group.missionData
    })
    
    SyncGroupState(groupId)
    
    return true
end

function FailMission(src, groupId, reason)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if not group.memberData[tostring(src)] then
        return false, 'not_in_group'
    end
    
    if group.state ~= Config.GroupStates.IN_PROGRESS then
        return false, 'no_mission_active'
    end
    
    group.state = Config.GroupStates.FINISHED
    group.missionData.failed = true
    group.missionData.failReason = reason or 'unknown'
    group.missionData.completedAt = os.time()
    
    BroadcastToGroup(groupId, 'vrf_groups:client:missionFailed', {
        reason = reason,
        missionData = group.missionData
    })
    
    SyncGroupState(groupId)
    
    return true
end

function DestroyGroup(src, groupId)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    BroadcastToGroup(groupId, 'vrf_groups:client:groupDestroyed', {
        reason = 'leader_destroyed'
    })
    
    for _, memberId in ipairs(group.members) do
        PlayerGroups[memberId] = nil
    end
    
    Groups[groupId] = nil
    
    return true
end

function TransferLeadershipExport(src, groupId, targetId)
    local group = Groups[groupId]
    
    if not group then
        return false, 'group_not_found'
    end
    
    if group.leader ~= src then
        return false, 'not_leader'
    end
    
    if not group.memberData[tostring(targetId)] then
        return false, 'not_a_member'
    end
    
    return TransferLeadership(groupId, targetId)
end
