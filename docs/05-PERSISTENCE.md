# 05 — Persistence, Profile Lifecycle & Schema Evolution

## 1. Chosen strategy

Use **ProfileStore** from the MadStudioRoblox project as the preferred session-locked data adapter, pinned to a verified release/commit when implementation starts. This supersedes the older ProfileService suggestion in the original brief. A different implementation is acceptable only if it demonstrably provides session locking, safe reconnects, retry/backoff, schema reconciliation and single-owner writes. **Do not build a custom homegrown locking algorithm if a maintained compatible library solves the need.**

ProfileStore's current API includes `ProfileStore.New`, `:StartSessionAsync`, `profile:Reconcile`, `profile.OnSessionEnd`, `profile:IsActive`, and `profile:EndSession`; verify the actual imported version before using it. `ProfileStore.Mock` supports isolated test profiles. ProfileStore already auto-saves; **do not add a second periodic `profile:Save()` job per player**. End the session on player leave and on shutdown. For ordinary rolls/places no save-on-action.

## 2. Durable profile shape (schema v1)

```json
{
  "schemaVersion": 1,
  "coins": 250,
  "inventory": [
    {"uid":"uid_001","catalogId":"modern_sofa"}
  ],
  "placed": [
    {"uid":"uid_002","catalogId":"rustic_table","cellX":8,"cellZ":6,"quarterTurns":1}
  ],
  "pityNonEpicStreak": 0,
  "upgrades": {"luck":0,"rollSpeed":0,"autoRoll":0,"placementSlots":0},
  "apartmentTier": 1,
  "magnate": {"remainingActiveSeconds":1800,"pendingVisit":false},
  "revision": 1
}
```

**Example only:** `uid_001` is illustrative; actual UID is server-generated. The saved `remainingActiveSeconds` is initialized from a server-random exponential draw, **not fixed to 1800**; shown value is sample data. No Roblox `Instance`, `Vector3`, `CFrame`, userdata, nonfinite number, cycles or functions can be persisted. Never store visual Parts or UI state in DataStore.

**In-memory-only state:** active offer ID, quote/budget, listing in-flight lock, client connection handles, command dedup cache, auto-roll temporary timers, UI animation progress, current world Models. Session expiry and fresh offer generation are recalculated when resuming. `AutoRoll` level is saved, but *currently running toggle* defaults OFF after reconnect to avoid surprise coin spending.

## 3. Invariants and validators

- `coins`: integer in `[0, GameConfig.currency.maxCoins]`.
- `pityNonEpicStreak`: integer in `[0, pityThreshold−1]`.
- `inventory/placed`: bounded arrays, no shared or duplicate `uid`; every `catalogId` exists.
- `placed`: valid integer cell coords, legal quarter turns, no geometry overlap under current tier/config and no capacity overflow.
- `upgrades`: levels in configured valid ranges; autoRoll ∈ `{0,1}`.
- `apartmentTier`: one of configured tiers. Never read a client-specified tier as authoritative.
- `magnate.remainingActiveSeconds`: finite nonnegative; at most one pending visit flag.
- `revision`: finite, monotonic integer.

On repairable old-data issues, migrate or sanitize with explicit logged reason and tests. On ambiguous ownership/conflicting inventory and placed state, **do not silently delete player furniture**. Quarantine/deny mutation, log and offer developer recovery path. On session/data-store outage, do not give the player a blank save that later overwrites real progress.

## 4. Session lifecycle pseudocode

```text
PlayerAdded:
  assign lifecycle LOADING
  profile = Store:StartSessionAsync(key, Cancel=player has left)
  if profile == nil: deny gameplay / kick with recoverable message
  profile:AddUserId(player.UserId) where compatible
  profile:Reconcile()
  migrate schema vN -> vN+1 (if required, tested and reversible)
  validate references and all persisted ranges
  attach OnSessionEnd => stop all economy commands; clean up; notify/reject
  if player has left while loading: EndSession and abort
  construct/reconcile apartment from plain data
  mark READY; publish sanitized initial snapshot

PlayerRemoving / BindToClose:
  atomically stop timers/auto-roll and in-flight command admission
  if profile exists: EndSession()
  remove references and world instances
```

Do not assume session lock release succeeded on a crash; the library handles collision semantics. Never force `Steal=true` during normal player load. A session can be lost unexpectedly: check `IsActive()` immediately before each no-yield economic mutation and abort after loss.

## 5. Studio and production separation

By default, **Studio uses ProfileStore.Mock**, which persists only within mock execution and must never touch production keys. For dedicated DataStore integration QA, switch explicitly to a separate **test published experience** and `developerTestStoreName`, with documented setup and safeguards; never enable Studio API access for the live production game just to ease testing. Roblox notes that Studio API service testing can access the same live data if configured unsafely.

## 6. Writes and session locking

- Ordinary state mutations update the active in-memory profile only; ProfileStore's auto-save persists periodically.
- `PlayerRemoving` / server close calls `EndSession()`; library performs final save and release where possible.
- Retry/backoff must follow the imported library's actual behavior; config numbers are for supplementary adapter operations **only** if these are truly needed, never a duplicate ProfileStore retry scheduler.
- Saved objects are versioned as a whole. Sale changes debit/credit/inventory together before the next persistence cycle; avoid storing partial sale ledger in separate keys.
- `profile:Save()` is reserved for future **explicitly approved critical durability use cases**; not called on every roll, sale or placement as part of MVP.

## 7. Migration and corruption recovery

Version field increments only when save structure changes. Write `migrateV1toV2` as a pure function with input/output tests and preserve a backup in development. Distinguish newly missing fields from corrupted conflicting data. Expose an internal diagnostic report (never client-facing raw profile) explaining schema, rejected record and recovery action.

## 8. Integration QA

1. Save and rejoin: coins, pity, upgrades, inventory and placed coordinates intact.
2. Join two server instances rapidly: one active owner, no stale overwrite; attempt simultaneous load.
3. Kill/crash server after sale but before the next auto-save: only **whole previous or whole new profile state**, never currency credited with furniture remaining consumed or vice versa.
4. Simulate ProfileStore failure to load: no player economic access, no blank replacement profile.
5. Simulate session end during a command: no post-lock currency update.
6. Test profile from Studio mock: verify no production key changed.
7. Test that the Magnate remaining-time/pending flag survives reconnect without reset or duplication.

**Release blocker:** Any reproducible item duplication, double-credit, silent profile recreation or invalid session ownership.
