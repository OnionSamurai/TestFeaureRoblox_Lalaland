# Architecture docs

Cross-cutting system design — boundaries, placement, networking, persistence, multiplace scale, and ops quality.

## Categories

### Bootstrap & layout

Where code lives and how it boots.

- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Startup-Single-Entry-Point]]
- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Namespace-Scripting-hierarchy]]
- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Server-Namespace-Hierarchy]]
- [[Kit/Feature/Architecture/Bootstrap-And-Layout/Module-workers-orchestration]]

### Networking

Remotes and client↔server contracts.

- [[Kit/Feature/Architecture/Networking/Server-Client-Relation]]
- [[Kit/Feature/Architecture/Networking/Client-Server-State-Remote]]
- [[Kit/Feature/Architecture/Networking/Remote-Networking-Patterns]]
- [[Kit/Feature/Architecture/Networking/Remote-Batch-Overhead]]

### Data & profile

Persistence and session data.

- [[Kit/Feature/Architecture/Data-And-Profile/Data-Storage-Design]]
- [[Kit/Feature/Architecture/Data-And-Profile/DataService]]
- [[Kit/Feature/Architecture/Data-And-Profile/Dataservice-race-condition]]

### Multiplace & scale

Cross-server, lobby/match, and many-entity systems.

- [[Kit/Feature/Architecture/Multiplace-And-Scale/Cross-Server-And-Lobby-Teleport]]
- [[Kit/Feature/Architecture/Multiplace-And-Scale/Horde-Path-Sharing]]

### Observability & quality

Logs, tests, CI.

- [[Kit/Feature/Architecture/Observability-And-Quality/Central-DebugLog-Architecture]]
- [[Kit/Feature/Architecture/Observability-And-Quality/TestpipeLine]]
