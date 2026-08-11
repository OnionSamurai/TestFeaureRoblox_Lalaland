# StarterKit (vendor)

Reusable Roblox starter kit — the **only code tree** meant to sync bidirectionally with RBXTemplate while you develop a game.

```text
vendor/StarterKit/
  shared/           # vfx, Status, Debug, config, Mocktest, world
  client/           # vfx, ui (AdminShell/LiveAdmin), bootstrap, world
  server/           # Remotes, bootstrap, LiveAdminConfig
  client_mocktest/  # Dev Admin Menu (G)
  server_mocktest/  # Mocktest registry + harnesses
```

- Edit kit code **here**.
- Sync with `scripts/template-kit.ps1 -Pull` / `-PushBack`.
- Game-only code stays in repo-root `src/`.
