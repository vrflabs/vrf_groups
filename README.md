# vrf_groups

A standalone group/party system for FiveM with a full mission lifecycle, NUI interface, and automatic framework detection. Built as a foundation for heists, jobs, and any content where players team up.

## Documentation

Full documentation — installation, configuration, commands, and the complete server/client export API — lives at:

**https://vrflabs.com/docs/vrf_groups/overview**

## Features

- Create, join, lock, and password-protect groups
- Invite system with cooldowns, expiry, and pending-invite limits
- Leader permissions: invite, kick, transfer leadership, destroy group
- Full mission lifecycle: start → progress updates → complete/fail
- Rejoin window — players who disconnect can rejoin their group
- Clean NUI group menu (`/vgroups`)
- Admin panel gated behind ACE permission
- Framework auto-detection: **qbx_core → qb-core → es_extended**
- Extensive server and client export API for integrating your own content

## Dependencies

- [ox_lib](https://github.com/overextended/ox_lib)
- One of: [qbx_core](https://github.com/Qbox-project/qbx_core), [qb-core](https://github.com/qbcore-framework/qb-core), or [es_extended](https://github.com/esx-framework/esx_core)

## Quick Start

```cfg
ensure ox_lib
ensure vrf_groups
```

Open the group menu in-game with `/vgroups`. See the [documentation](https://vrflabs.com/docs/vrf_groups/overview) for configuration and integration guides.

## License

Released under the [MIT License](LICENSE). Copyright (c) 2026 VRF LABS.
