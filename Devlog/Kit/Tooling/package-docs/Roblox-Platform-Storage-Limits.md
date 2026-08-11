# Roblox platform limits: place size, DataStores, MemoryStores

Project reference for **serialized place upload**, **DataStore** (persistent), and **MemoryStore** (ephemeral cross-server RAM). Numbers come from Creator Hub docs; Roblox adjusts limits over time—re-check links before committing to architecture.

---

## Place upload (serialized place)

| Topic | Typical limit |
|-------|----------------|
| Single place publish / saved file size | **100 MB** (104,857,600 bytes)—large experiences may fail saves or uploads |

### What counts

Content stored in the place (Terrain, instances in Workspace, mesh/audio in containers, scripts, etc.) contributes. Moving assets between **`ReplicatedStorage`** and **`ServerStorage`** changes replication semantics, **not** how much contributes to serialized place footprint when those instances still live in the place file.

### References

- [Create and publish experiences and places](https://create.roblox.com/docs/production/publishing/publishing-experiences-and-places)
- [Place files](https://create.roblox.com/docs/projects/place-files)

---

## DataStores (`DataStoreService` / ordered stores)

Persistent, versioned **key-value** storage per universe. Suited for player profiles, inventories, progression—not for storing large meshes as place substitutes.

### Data shape (per-entry)

| Component | Limit |
|-----------|-------|
| Data store **name** | 50 characters |
| **Key** name | 50 characters |
| **Scope** | 50 characters |
| Stored **value** (serialized string) | **4,194,304 characters** per key |

### Throughput (per-key, rolling window)

Roblox applies **per-key** throughput quotas (examined over a recent interval; denial surfaces as `DatastoreThrottled` or `KeyThrottled`):

| Direction | Typical doc limit |
|-----------|-------------------|
| Read throughput | **25 MB/minute** |
| Write throughput | **4 MB/minute** |

Each request rounds up for throughput accounting (details in official doc).

Additional **experience-wide** and **server** request budgets, queues, and optional override APIs apply (`GetRequestBudgetForRequestType`, `SetRateLimitForRequestType`). Studio Run mode may use stricter static caps than production.

### Total storage (documented trajectory)

Docs describe a future **experience-level** cap:

`Total latest-version storage limit = 100 MB + (1 MB × lifetime user count)`

Deleted/replaced versions may remain visible via versioning APIs but **may not count** toward the advertised quota slice—see current Creator Hub text.

### Observability / policy changes

Use dashboards and announcements for rollout timing; Roblox has signaled ongoing **storage and access policy** tightening—verify quotas on your universe before relying on undocumented behavior.

### References

- [Data store error codes and limits](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits)
- [Data store observability](https://create.roblox.com/docs/cloud-services/data-stores/observability)
- Open Cloud REST throttling differs (e.g. per-universe REST limits): [Rate limits and throttling (Open Cloud)](https://create.roblox.com/docs/cloud/guides/data-stores/throttling)

---

## MemoryStores (`MemoryStoreService`)

Ephemeral structured memory shared across servers in an experience—matchmaking fingerprints, hot leaderboards windows, transient session blobs. **Not** a durability replacement for DataStores.

### Quotas

| Topic | Typical limit |
|-------|----------------|
| Experience **memory** | **64 KB + 1.2 KB × (concurrent users)** |
| Request **units/minute** | **1000 + 120 × (concurrent users)** (specific APIs may cost more than 1 unit) |
| Single sorted map **or** queue | Up to **1,000,000 items** and up to **100 MB** total for that structure |
| Single **stored value** | **32 KB** (oversize ⇒ `ItemValueSizeTooLarge`) |

TTL/expiry frees quota when entries expire or are removed.

### References

- [Memory stores](https://create.roblox.com/docs/cloud-services/memory-stores)
- [Partitions and data distribution](https://create.roblox.com/docs/cloud-services/memory-stores/per-partition-limits)

---

## Quick comparison for asset strategy

| Need | Prefer |
|------|--------|
| Shipped meshes/VFX/audio in-world | Serialized place budget (reuse IDs, modular assets, staged loading—see PlaceLimit strategy doc) |
| Permanent player/account state | **DataStore** (respect per-key size + throughput) |
| Cross-server ephemeral / fast churn | **MemoryStore** (strict value size + memory ceiling) |

---

## Related project docs

- [Devlog/Feature/CoreLog/PlaceLimit-strategy.md](../Devlog/Feature/CoreLog/PlaceLimit-strategy.md) — hybrid load and UX
- [Devlog/Guideline/Data-Storage-Design.md](../Devlog/Guideline/Data-Storage-Design.md) — profile module layout
