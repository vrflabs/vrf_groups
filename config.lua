Config = Config or {}

-- 'auto' detects qbx_core → qb-core → es_extended in that order.
-- Override with 'qbx', 'qb', or 'esx' to force a specific framework.
Config.Framework = 'auto'

Config.MaxMembers = 6
Config.InviteCooldown = 5
Config.RejoinWindow = 20 * 60
Config.CleanupInterval = 60
Config.MaxGroupsPerPlayer = 1
Config.MaxInvitesPerPlayer = 3

Config.GroupStates = {
    CREATED = 'created',
    INVITING = 'inviting',
    STARTING = 'starting',
    IN_PROGRESS = 'in_progress',
    FINISHED = 'finished',
    DESTROYED = 'destroyed'
}

Config.DefaultPermissions = {
    leader = {
        invite = true,
        kick = true,
        startMission = true,
        setLocked = true,
        setPassword = true,
        transferLeader = true,
        destroyGroup = true
    },
    member = {
        invite = false,
        kick = false,
        startMission = false,
        leave = true
    }
}

Config.NotifyDuration = 5000
