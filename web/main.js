const isDebug = location.protocol !== 'https:';

function getResourceName() {
    return isDebug ? 'vrf_groups' : window.GetParentResourceName();
}

let audioCtx = null;
function playHUDFeedback(type) {
    try {
        if (!audioCtx) {
            audioCtx = new (window.AudioContext || window.webkitAudioContext)();
        }
        if (audioCtx.state === 'suspended') {
            audioCtx.resume();
        }
        const osc = audioCtx.createOscillator();
        const gain = audioCtx.createGain();
        osc.connect(gain);
        gain.connect(audioCtx.destination);
        if (type === 'hover') {
            osc.type = 'sine';
            osc.frequency.setValueAtTime(1400, audioCtx.currentTime);
            osc.frequency.exponentialRampToValueAtTime(1800, audioCtx.currentTime + 0.04);
            gain.gain.setValueAtTime(0.012, audioCtx.currentTime);
            gain.gain.exponentialRampToValueAtTime(0.0001, audioCtx.currentTime + 0.04);
            osc.start();
            osc.stop(audioCtx.currentTime + 0.04);
        } else if (type === 'click') {
            osc.type = 'triangle';
            osc.frequency.setValueAtTime(800, audioCtx.currentTime);
            osc.frequency.exponentialRampToValueAtTime(450, audioCtx.currentTime + 0.08);
            gain.gain.setValueAtTime(0.03, audioCtx.currentTime);
            gain.gain.exponentialRampToValueAtTime(0.0001, audioCtx.currentTime + 0.08);
            osc.start();
            osc.stop(audioCtx.currentTime + 0.08);
        }
    } catch (e) {
        console.error("[HUD Audio] Error playing synthesizer feedback", e);
    }
}

async function nuiFetch(event, data = {}, mockResponse = null) {
    if (isDebug) {
        console.log(`[DEBUG] NUI Fetch: ${event}`, data);
        return mockResponse;
    }
    const response = await fetch(`https://${getResourceName()}/${event}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(data),
    });
    return response.json();
}

const state = {
    visible: false,
    myServerId: null,
    currentTab: 'my-group',
    group: null,
    groups: [],
    invites: [],
    adminStats: { totalGroups: 0, activeGroups: 0, totalPlayers: 0, pendingInvites: 0 }
};

const el = {
    app:               document.getElementById('app'),
    closeBtn:          document.getElementById('closeBtn'),
    tabs:              document.querySelectorAll('.nav-item'),
    tabContents:       document.querySelectorAll('.tab-content'),
    noGroup:           document.getElementById('no-group'),
    inGroup:           document.getElementById('in-group'),
    createGroupBtn:    document.getElementById('createGroupBtn'),
    currentGroupId:    document.getElementById('currentGroupId'),
    groupState:        document.getElementById('groupState'),
    memberCount:       document.getElementById('memberCount'),
    maxMembers:        document.getElementById('maxMembers'),
    membersList:       document.getElementById('membersList'),
    leaderActions:     document.getElementById('leader-actions'),
    inviteBtn:         document.getElementById('inviteBtn'),
    leaveBtn:          document.getElementById('leaveBtn'),
    lockBtn:           document.getElementById('lockBtn'),
    lockBtnLabel:      document.getElementById('lockBtnLabel'),
    destroyBtn:        document.getElementById('destroyBtn'),
    totalGroups:       document.getElementById('totalGroups'),
    groupsList:        document.getElementById('groupsList'),
    noInvites:         document.getElementById('no-invites'),
    invitesList:       document.getElementById('invitesList'),
    adminTotalGroups:  document.getElementById('adminTotalGroups'),
    adminActiveGroups: document.getElementById('adminActiveGroups'),
    adminTotalPlayers: document.getElementById('adminTotalPlayers'),
    adminPendingInvites:document.getElementById('adminPendingInvites'),
    refreshAdminBtn:   document.getElementById('refreshAdminBtn'),
    adminGroupsList:   document.getElementById('adminGroupsList'),
    modal:             document.getElementById('modal'),
    modalTitle:        document.getElementById('modalTitle'),
    modalBody:         document.getElementById('modalBody'),
    modalClose:        document.getElementById('modalClose'),
    // sidebar extras
    sidebarGroupCard:  document.getElementById('sidebar-group-card'),
    sidebarInviteCard: document.getElementById('sidebar-invite-card'),
    sidebarNoGroup:    document.getElementById('sidebar-no-group'),
    sgcName:           document.getElementById('sgcName'),
    sgcState:          document.getElementById('sgcState'),
    sgcId:             document.getElementById('sgcId'),
    sgcMemberCount:    document.getElementById('sgcMemberCount'),
    sgcMaxMembers:     document.getElementById('sgcMaxMembers'),
    sgcRole:           document.getElementById('sgcRole'),
    sgcCreated:        document.getElementById('sgcCreated'),
    inviteBadge:       document.getElementById('inviteBadge'),
    openSlotsText:     document.getElementById('openSlotsText'),
};

function updateNavIndicator() {
    const activeTabEl = Array.from(el.tabs).find(t => t.dataset.tab === state.currentTab);
    const indicator = document.querySelector('.nav-indicator');
    if (activeTabEl && indicator) {
        const navRect = document.querySelector('.sidebar-nav').getBoundingClientRect();
        const tabRect = activeTabEl.getBoundingClientRect();
        indicator.style.left = `${tabRect.left - navRect.left}px`;
        indicator.style.width = `${tabRect.width}px`;
        indicator.style.opacity = '1';
    } else if (indicator) {
        indicator.style.opacity = '0';
    }
}

function setVisible(visible) {
    state.visible = visible;
    el.app.style.display = visible ? 'flex' : 'none';
    if (visible) {
        setTimeout(updateNavIndicator, 60);
    }
}

function getPlayerServerId() {
    return state.myServerId || (isDebug ? 1 : 0);
}

function switchTab(tabId) {
    state.currentTab = tabId;
    el.tabs.forEach(t => t.classList.toggle('active', t.dataset.tab === tabId));
    el.tabContents.forEach(c => c.classList.toggle('active', c.id === tabId));
    if (tabId === 'groups') fetchAllGroups();
    else if (tabId === 'admin') fetchAdminStats();
    updateNavIndicator();
}
window.switchTab = switchTab;

// ── Avatar ring colors ──────────────────────────
const RING_COLORS = ['#7c3aed','#3b82f6','#22c55e','#f59e0b','#ef4444','#ec4899','#06b6d4','#8b5cf6'];

function updateMyGroupUI() {
    if (state.group) {
        el.noGroup.classList.add('hidden');
        el.inGroup.classList.remove('hidden');
        el.sidebarNoGroup.classList.add('hidden');
        el.sidebarGroupCard.classList.remove('hidden');

        const gId = state.group.groupId || state.group.id || '—';
        const parts = gId.split('_');
        const shortId = parts.length > 1 ? `#${parts[parts.length - 1].slice(-5)}` : gId;
        const stateText = (state.group.state || 'created').toUpperCase();
        const members   = state.group.members ? state.group.members.length : 0;
        const maxMem    = state.group.maxMembers || 6;

        // main header
        el.currentGroupId.textContent = `Group ${shortId}`;
        el.groupState.textContent     = stateText;
        el.memberCount.textContent    = members;
        el.maxMembers.textContent     = maxMem;
        if (el.openSlotsText) el.openSlotsText.textContent = `Open Slots: ${Math.max(0, maxMem - members)}`;

        // sidebar
        el.sgcName.textContent        = `Group ${shortId}`;
        el.sgcState.textContent       = stateText;
        el.sgcId.textContent          = `Full ID: ${gId}`;
        el.sgcMemberCount.textContent = members;
        el.sgcMaxMembers.textContent  = maxMem;

        if (state.group.createdAt) {
            const d = new Date(state.group.createdAt * 1000);
            el.sgcCreated.textContent = d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
        }

        renderMembers();

        const isLeader = state.group.leader === getPlayerServerId();
        el.leaderActions.classList.toggle('hidden', !isLeader);

        if (isLeader) {
            el.sgcRole.textContent  = 'LEADER';
            el.sgcRole.className    = 'badge badge-warning';
            el.sidebarInviteCard.classList.remove('hidden');
            if (el.lockBtnLabel) {
                el.lockBtnLabel.textContent = state.group.locked ? 'Unlock Group' : 'Group Settings';
            }
        } else {
            el.sgcRole.textContent  = 'MEMBER';
            el.sgcRole.className    = 'badge badge-info';
            el.sidebarInviteCard.classList.add('hidden');
        }

        const readyLabel = document.getElementById('readyStateLabel');
        const readyDesc  = document.getElementById('readyStateDesc');
        const readyIcon  = document.getElementById('readyIconContainer');

        if (readyLabel && readyDesc && readyIcon && state.group) {
            const myId = getPlayerServerId();
            const isReady = !!(state.group.memberData && state.group.memberData[String(myId)] && state.group.memberData[String(myId)].ready);
            if (isReady) {
                readyLabel.textContent = 'YOU ARE READY';
                readyLabel.className   = 'ac-title ac-green';
                readyDesc.textContent  = 'Ready for setup. Click to toggle off.';
                readyIcon.className    = 'ac-icon ac-icon-green';
                readyIcon.innerHTML    = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#00ff87" stroke-width="2.5"><polyline points="20 6 9 17 4 12"/></svg>`;
            } else {
                readyLabel.textContent = 'SET STATUS: READY';
                readyLabel.className   = 'ac-title ac-blue';
                readyDesc.textContent  = 'Signal the group leader that you are ready';
                readyIcon.className    = 'ac-icon ac-icon-blue';
                readyIcon.innerHTML    = `<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#00e5ff" stroke-width="2"><polyline points="20 6 9 17 4 12"/></svg>`;
            }
        }
    } else {
        el.noGroup.classList.remove('hidden');
        el.inGroup.classList.add('hidden');
        el.sidebarGroupCard.classList.add('hidden');
        el.sidebarInviteCard.classList.add('hidden');
        el.sidebarNoGroup.classList.remove('hidden');
    }
}

function renderMembers() {
    if (!state.group || !state.group.members) { el.membersList.innerHTML = ''; return; }

    const members    = state.group.members;
    const memberData = state.group.memberData || {};
    const amLeader   = state.group.leader === getPlayerServerId();

    el.membersList.innerHTML = members.map((memberId, idx) => {
        const data     = memberData[String(memberId)] || {};
        const isLeader = state.group.leader === memberId;
        const name     = data.name || `Player ${memberId}`;
        const handle   = `@${name.toLowerCase().replace(/\s+/g, '')}`;
        const initial  = name.charAt(0).toUpperCase();
        const ring     = isLeader ? '#7c3aed' : RING_COLORS[idx % RING_COLORS.length];
        const isReady  = !!data.ready;
        
        const readyBadge = isReady
            ? `<span class="badge badge-success">READY</span>`
            : `<span class="badge badge-info" style="opacity: 0.55; border-color: rgba(0, 229, 255, 0.15)">NOT READY</span>`;

        return `
        <li class="member-item" style="--i: ${idx}">
            <div class="member-left">
                <div class="member-avatar-wrap">
                    <div class="member-avatar">${initial}</div>
                    <div class="avatar-ring" style="--ring:${ring}"></div>
                    <div class="avatar-dot"></div>
                </div>
                <div class="member-info">
                    <span class="member-name">${name}</span>
                    <span class="member-handle">${handle}</span>
                </div>
            </div>
            <div class="member-right">
                <div style="display: flex; align-items: center; gap: 8px; margin-right: 8px;">
                    ${readyBadge}
                    ${isLeader
                        ? `<span class="badge badge-warning">LEADER</span>
                           <span class="leader-crown">
                             <svg width="17" height="17" viewBox="0 0 24 24" fill="#a78bfa">
                               <path d="M2 4l3 12h14l3-12-6 4-4-7-4 7-6-4z"/>
                             </svg>
                           </span>`
                        : `<span class="badge badge-info">MEMBER</span>`
                    }
                </div>
                ${!isLeader && amLeader
                    ? `<button class="btn-make-leader" onclick="transferLeadership(${memberId})">
                         <svg width="11" height="11" viewBox="0 0 24 24" fill="#a78bfa"><path d="M2 4l3 12h14l3-12-6 4-4-7-4 7-6-4z"/></svg>
                         Make Leader
                       </button>
                       <button class="btn-kick" onclick="kickMember(${memberId})">
                         <svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M16 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="8.5" cy="7" r="4"/><line x1="18" y1="8" x2="23" y2="13"/><line x1="23" y1="8" x2="18" y2="13"/></svg>
                         Kick
                       </button>
                       <button class="btn-more">
                         <svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><circle cx="12" cy="5" r="1.5"/><circle cx="12" cy="12" r="1.5"/><circle cx="12" cy="19" r="1.5"/></svg>
                       </button>`
                    : ''}
            </div>
        </li>`;
    }).join('');
}

async function fetchAllGroups() {
    const response = await nuiFetch('getAllGroups', {}, {
        groups: isDebug ? [
            { id: 'group_1_1', leader: 1, memberCount: 4, state: 'created', locked: false },
            { id: 'group_2_2', leader: 5, memberCount: 2, state: 'created', locked: true },
        ] : []
    });
    if (response && response.groups) state.groups = response.groups;
    renderGroupsList();
}

function renderGroupsList() {
    el.totalGroups.textContent = state.groups.length;
    if (state.groups.length === 0) {
        el.groupsList.innerHTML = `<div class="empty-state"><svg width="36" height="36" viewBox="0 0 24 24" fill="none" stroke="#2a2d45" stroke-width="1.5"><path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87M16 3.13a4 4 0 0 1 0 7.75"/></svg><p>No active groups</p></div>`;
        return;
    }
    el.groupsList.innerHTML = state.groups.map((g, idx) => {
        const parts = g.id.split('_');
        const shortId = parts.length > 1 ? `#${parts[parts.length - 1].slice(-5)}` : g.id;
        return `
        <div class="group-card" style="--i: ${idx}">
            <div class="group-card-info">
                <span class="group-card-title">Group ${shortId}</span>
                <span class="group-card-meta">Leader ID: ${g.leader} &nbsp;|&nbsp; ${g.memberCount} members${g.locked ? ' &nbsp;🔒' : ''}</span>
            </div>
            ${!state.group && g.state === 'created'
                ? `<button class="btn btn-primary" style="font-size:12px;padding:6px 12px" onclick="joinGroup('${g.id}')">Join</button>`
                : `<span class="badge badge-${g.state === 'in_progress' ? 'warning' : 'success'}">${g.state.toUpperCase()}</span>`}
        </div>`;
    }).join('');
}

function renderInvites() {
    const count = state.invites.length;
    if (el.inviteBadge) {
        el.inviteBadge.style.display = count > 0 ? 'inline-flex' : 'none';
        el.inviteBadge.textContent   = count;
    }
    if (count === 0) {
        el.noInvites.classList.remove('hidden');
        el.invitesList.innerHTML = '';
        return;
    }
    el.noInvites.classList.add('hidden');
    el.invitesList.innerHTML = state.invites.map((inv, idx) => `
        <li class="invite-item" style="--i: ${idx}">
            <div class="ia-circle">${(inv.inviterName || 'U').charAt(0).toUpperCase()}</div>
            <div class="invite-info">
                <span class="invite-from">Invite from <strong>${inv.inviterName || 'Unknown'}</strong></span>
                <span class="invite-group">Group: ${inv.groupId || '—'}</span>
            </div>
            <div class="invite-actions">
                <button class="btn-accept"  onclick="acceptInvite('${inv.id}')">Accept</button>
                <button class="btn-decline" onclick="declineInvite('${inv.id}')">Decline</button>
            </div>
        </li>`).join('');
}

async function fetchAdminStats() {
    const response = await nuiFetch('getAdminStats', {}, {
        totalGroups: isDebug ? 5 : 0, activeGroups: isDebug ? 2 : 0,
        totalPlayers: isDebug ? 8 : 0, pendingInvites: isDebug ? 1 : 0, groups: []
    });
    if (!response) return;
    el.adminTotalGroups.textContent    = response.totalGroups    || 0;
    el.adminActiveGroups.textContent   = response.activeGroups   || 0;
    el.adminTotalPlayers.textContent   = response.totalPlayers   || 0;
    el.adminPendingInvites.textContent = response.pendingInvites || 0;
    if (response.groups) {
        el.adminGroupsList.innerHTML = response.groups.length === 0
            ? '<div class="empty-state"><p>No groups</p></div>'
            : response.groups.map((g, idx) => `
                <div class="admin-group-item" style="--i: ${idx}">
                    <span style="font-weight:600;color:#e2e8f0">${g.id}</span>
                    <span>Leader: ${g.leader} | ${g.memberCount} members</span>
                    <button class="btn-kick" style="font-size:11px" onclick="adminDestroyGroup('${g.id}')">Destroy</button>
                </div>`).join('');
    }
}

// ── Modal helpers ──────────────────────────────
function showModal(title, content) {
    el.modalTitle.textContent = title;
    el.modalBody.innerHTML    = content;
    el.modal.classList.remove('hidden');
}
function hideModal() { el.modal.classList.add('hidden'); }

function showCreateGroupModal() {
    showModal('Create Group', `
        <p style="font-size:13px;color:#8892aa;margin-bottom:16px">Start a new group and invite players to join.</p>
        <div class="form-actions">
            <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
            <button class="btn btn-primary" onclick="createGroup()">Create</button>
        </div>`);
}

function showInviteModal() {
    showModal('Invite Player', `
        <div class="form-group">
            <label class="form-label">Player Server ID</label>
            <input type="number" class="form-input" id="invitePlayerId" placeholder="Enter player ID">
        </div>
        <div class="form-actions">
            <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
            <button class="btn btn-primary" onclick="invitePlayer()">Send Invite</button>
        </div>`);
}

// ── Actions ────────────────────────────────────
async function createGroup() {
    hideModal();
    await nuiFetch('createGroup', {}, { success: true, groupId: 'group_test_1' });
}

async function invitePlayer() {
    const targetId = parseInt(document.getElementById('invitePlayerId').value);
    if (!targetId) return;
    const response = await nuiFetch('invitePlayer', {
        targetId,
        groupId: state.group ? (state.group.groupId || state.group.id) : null
    }, { success: true });
    if (response && response.success) hideModal();
}

async function joinGroup(groupId) {
    const group = state.groups.find(g => g.id === groupId);
    if (group && group.locked) {
        showModal('Enter Password', `
            <div class="form-group">
                <label class="form-label">This group is password protected</label>
                <input type="text" class="form-input" id="joinPassword" placeholder="Enter password">
            </div>
            <div class="form-actions">
                <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
                <button class="btn btn-primary" onclick="joinWithPassword('${groupId}')">Join</button>
            </div>`);
    } else {
        await nuiFetch('joinGroup', { groupId }, { success: true });
    }
}

async function joinWithPassword(groupId) {
    const password = document.getElementById('joinPassword').value;
    const response = await nuiFetch('joinGroup', { groupId, password }, { success: true });
    if (response && response.success) hideModal();
}

async function leaveGroup() {
    if (!state.group) return;
    const response = await nuiFetch('leaveGroup', {
        groupId: state.group.groupId || state.group.id
    }, { success: true });
    if (response && response.success) { state.group = null; updateMyGroupUI(); }
}

async function kickMember(targetId) {
    if (!state.group) return;
    await nuiFetch('kickMember', { targetId, groupId: state.group.groupId || state.group.id }, { success: true });
}

async function transferLeadership(targetId) {
    if (!state.group) return;
    await nuiFetch('transferLeadership', { groupId: state.group.groupId || state.group.id, targetId }, { success: true });
}

async function toggleGroupLock() {
    if (!state.group) return;
    if (!state.group.locked) {
        showModal('Lock Group', `
            <div class="form-group">
                <label class="form-label">Password (optional)</label>
                <input type="text" class="form-input" id="lockPassword" placeholder="Leave empty for no password">
            </div>
            <div class="form-actions">
                <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
                <button class="btn btn-primary" onclick="applyGroupLock(true)">Lock Group</button>
            </div>`);
    } else {
        await applyGroupLock(false);
    }
}

async function applyGroupLock(locked) {
    if (!state.group) return;
    const pwEl    = document.getElementById('lockPassword');
    const password = pwEl ? pwEl.value || null : null;
    hideModal();
    const response = await nuiFetch('setGroupLock', {
        groupId: state.group.groupId || state.group.id, locked, password
    }, { success: true });
    if (response && response.success) {
        state.group.locked = locked;
        if (el.lockBtnLabel) el.lockBtnLabel.textContent = locked ? 'Unlock Group' : 'Group Settings';
    }
}

function showDestroyModal() {
    showModal('Danger Zone', `
        <p style="font-size:13px;color:#8892aa;margin-bottom:12px">Choose an action for your group:</p>
        <div style="display:flex;flex-direction:column;gap:8px;margin-bottom:16px">
            <button class="btn btn-ghost" style="justify-content:flex-start;gap:10px" onclick="hideModal();toggleGroupLock()">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="3" y="11" width="18" height="11" rx="2" ry="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/></svg>
                ${state.group && state.group.locked ? 'Unlock Group' : 'Lock Group'}
            </button>
            <button class="btn btn-danger" style="justify-content:flex-start;gap:10px" onclick="hideModal();confirmDestroyGroup()">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14H6L5 6"/><path d="M10 11v6M14 11v6"/><path d="M9 6V4h6v2"/></svg>
                Disband Group
            </button>
        </div>
        <div class="form-actions" style="margin-top:0">
            <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
        </div>`);
}

async function confirmDestroyGroup() {
    if (!state.group) return;
    const response = await nuiFetch('destroyGroup', {
        groupId: state.group.groupId || state.group.id
    }, { success: true });
    if (response && response.success) { state.group = null; updateMyGroupUI(); }
}

async function acceptInvite(inviteId) {
    const response = await nuiFetch('acceptInvite', { inviteId }, { success: true });
    if (response && response.success) {
        state.invites = state.invites.filter(i => i.id !== inviteId);
        renderInvites();
    }
}

async function declineInvite(inviteId) {
    const response = await nuiFetch('declineInvite', { inviteId }, { success: true });
    if (response && response.success) {
        state.invites = state.invites.filter(i => i.id !== inviteId);
        renderInvites();
    }
}

async function adminDestroyGroup(groupId) {
    showModal('Destroy Group', `
        <p style="font-size:13px;color:#8892aa;margin-bottom:16px">Destroy group <strong style="color:#e2e8f0">${groupId}</strong>? This cannot be undone.</p>
        <div class="form-actions">
            <button class="btn btn-ghost" onclick="hideModal()">Cancel</button>
            <button class="btn btn-danger" onclick="confirmAdminDestroyGroup('${groupId}')">Destroy</button>
        </div>`);
}

async function confirmAdminDestroyGroup(groupId) {
    hideModal();
    const response = await nuiFetch('adminDestroyGroup', { groupId }, { success: true });
    if (response && response.success) fetchAdminStats();
}

function closeUI() {
    setVisible(false);
    nuiFetch('close', {}, { success: true });
}

// ── NUI message handler ────────────────────────
window.addEventListener('message', (event) => {
    const { action, data } = event.data;
    switch (action) {
        case 'open':
            setVisible(true);
            break;
        case 'close':
            setVisible(false);
            break;
        case 'setVisible':
            setVisible(data.visible);
            break;
        case 'syncState':
        case 'groupCreated':
            if (data && data.myServerId) state.myServerId = data.myServerId;
            state.group = (data && data.group) ? data.group : data;
            updateMyGroupUI();
            break;
        case 'groupDestroyed':
        case 'kicked':
            state.group = null;
            updateMyGroupUI();
            break;
        case 'inviteReceived':
            state.invites.push(data);
            renderInvites();
            break;
        case 'clearInvites':
            state.invites = [];
            renderInvites();
            break;
        case 'inviteExpired':
            state.invites = state.invites.filter(i => i.id !== data.inviteId && i.inviteId !== data.inviteId);
            renderInvites();
            break;
        case 'receiveAllGroups':
            if (data && data.groups) {
                state.groups = data.groups;
                renderGroupsList();
            }
            break;
        case 'receiveAdminStats':
            if (data) {
                el.adminTotalGroups.textContent    = data.totalGroups    || 0;
                el.adminActiveGroups.textContent   = data.activeGroups   || 0;
                el.adminTotalPlayers.textContent   = data.totalPlayers   || 0;
                el.adminPendingInvites.textContent = data.pendingInvites || 0;
                if (data.groups) {
                    el.adminGroupsList.innerHTML = data.groups.map((g, idx) => `
                        <div class="admin-group-item" style="--i: ${idx}">
                            <span style="font-weight:600;color:#e2e8f0">${g.id}</span>
                            <span>Leader: ${g.leader} | ${g.memberCount} members</span>
                            <button class="btn-kick" style="font-size:11px" onclick="adminDestroyGroup('${g.id}')">Destroy</button>
                        </div>`).join('');
                }
            }
            break;
    }
});

// ── Keyboard shortcut ──────────────────────────
document.addEventListener('keydown', e => { if (e.key === 'Escape' && state.visible) closeUI(); });

// ── Event listeners ────────────────────────────
el.closeBtn.addEventListener('click', closeUI);
el.createGroupBtn.addEventListener('click', showCreateGroupModal);
el.inviteBtn.addEventListener('click', showInviteModal);
el.leaveBtn.addEventListener('click', leaveGroup);
el.lockBtn.addEventListener('click', toggleGroupLock);
el.destroyBtn.addEventListener('click', showDestroyModal);
el.refreshAdminBtn.addEventListener('click', fetchAdminStats);
el.modalClose.addEventListener('click', hideModal);
el.modal.addEventListener('click', e => { if (e.target === el.modal) hideModal(); });
el.tabs.forEach(tab => tab.addEventListener('click', () => switchTab(tab.dataset.tab)));
window.addEventListener('resize', () => { if (state.visible) updateNavIndicator(); });

document.addEventListener('mouseover', e => {
    const target = e.target.closest('button, .nav-item, .action-card, .group-card, .btn-accept, .btn-decline, .btn-kick, .btn-make-leader, .btn-more, .tb-close, .form-input');
    // relatedTarget = element the pointer came from; if it's inside the same
    // target, the pointer never left it — don't replay the hover sound
    if (target && !target.contains(e.relatedTarget)) playHUDFeedback('hover');
});

document.addEventListener('click', e => {
    const target = e.target.closest('button, .nav-item, .action-card, .group-card, .btn-accept, .btn-decline, .btn-kick, .btn-make-leader, .btn-more, .tb-close');
    if (target) playHUDFeedback('click');
});

async function toggleReadyState() {
    const myId = getPlayerServerId();
    if (!state.group || !state.group.memberData) return;
    const currentReady = !!(state.group.memberData[String(myId)] && state.group.memberData[String(myId)].ready);
    const newReady = !currentReady;
    if (state.group.memberData[String(myId)]) {
        state.group.memberData[String(myId)].ready = newReady;
    }
    updateMyGroupUI();
    await nuiFetch('toggleReady', { ready: newReady }, { success: true });
}

// ── Global function exports ────────────────────
window.kickMember             = kickMember;
window.transferLeadership     = transferLeadership;
window.joinGroup              = joinGroup;
window.joinWithPassword       = joinWithPassword;
window.acceptInvite           = acceptInvite;
window.declineInvite          = declineInvite;
window.adminDestroyGroup      = adminDestroyGroup;
window.confirmAdminDestroyGroup = confirmAdminDestroyGroup;
window.confirmDestroyGroup    = confirmDestroyGroup;
window.applyGroupLock         = applyGroupLock;
window.createGroup            = createGroup;
window.invitePlayer           = invitePlayer;
window.hideModal              = hideModal;
window.showInviteModal        = showInviteModal;
window.showCreateGroupModal   = showCreateGroupModal;
window.toggleReadyState       = toggleReadyState;

// ── Debug mode ────────────────────────────────
if (isDebug) {
    setVisible(true);
    state.myServerId = 1;
    state.group = {
        id: 'group_test_1', groupId: 'group_test_1', name: 'Test Group',
        leader: 1, members: [1, 2, 3],
        memberData: {
            '1': { name: 'You (Leader)', isLeader: true },
            '2': { name: 'Player Two',   isLeader: false },
            '3': { name: 'Player Three', isLeader: false },
        },
        state: 'created', locked: false, maxMembers: 6, createdAt: 1716508800
    };
    updateMyGroupUI();
    state.invites = [{ id: 'invite_1', inviteId: 'invite_1', groupId: 'group_2_2', inviterName: 'JohnDoe' }];
    renderInvites();
}
