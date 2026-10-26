# 14 — Technical Source References (checked 2026-10-26)

Prioritize the actual API that is present in the implemented toolchain over tutorial recollections. These references define the engineering assumptions in this package.

## Official Roblox Creator Hub

- [Data stores](https://create.roblox.com/docs/cloud-services/data-stores) — server-only DataStore usage, `UpdateAsync`, Studio API access caveats and datastore limits.
- [Implement player data and purchasing systems](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing) — session locking motivation, failure modes and safe data lifecycle.
- [Securing the client-server boundary](https://create.roblox.com/docs/scripting/security/client-server-boundary) — authoritative validation and rate limiting.
- [Remote events and callbacks](https://create.roblox.com/docs/scripting/events/remote) — client/server replication contract, argument transport and limitations.
- [RemoteEvent API](https://create.roblox.com/docs/reference/engine/classes/RemoteEvent) — current engine remote-event behavior and throttling.
- [Model API](https://create.roblox.com/docs/reference/engine/classes/Model) — `PrimaryPart`, pivot semantics and hierarchy.
- [Pivot tools](https://create.roblox.com/docs/studio/pivot-tools) — `GetPivot`, `PivotTo` and `PivotOffset`.
- [WorldRoot:GetPartBoundsInBox](https://create.roblox.com/docs/reference/engine/classes/WorldRoot/GetPartBoundsInBox) — optional spatial cross-check; authoritative placement uses grid occupancy first.
- [Material enum](https://create.roblox.com/docs/reference/engine/enums/Material) — confirms `SmoothPlastic`, `Wood`, `Fabric` and `Neon` as Roblox materials.
- [Luau type checking](https://create.roblox.com/docs/luau/type-checking) — strict typing semantics.
- [MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler) — profiling runtime cost in Studio.

## Rojo

- [Rojo v7 project format](https://rojo.space/docs/v7/project-format/) — DataModel tree mapping, `$path`, `name` and project settings.
- [Rojo v7 sync details](https://rojo.space/docs/v7/sync-details/) — mapping `.server.lua(u)` / `.client.lua(u)` / `.lua(u)` and directory conventions. Confirm actual extension rules in installed Rojo version.

## ProfileStore

- [MadStudioRoblox/ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) — source repository; pin version, review license and import path before use.
- [ProfileStore API](https://github.com/MadStudioRoblox/ProfileStore/blob/main/docs/api.md) — `StartSessionAsync`, `Reconcile`, `EndSession`, `.Mock`, session loss hooks and save behavior.

## Engineering caveats

1. Source pages can evolve. Capture a pinned library/CLI commit or version when implementation begins, rather than treating a 2026-10-26 browse as permanent evidence.
2. The original phrase "ProfileService or equivalent" is upgraded to a **ProfileStore-preferred** requirement; adapters must preserve lock semantics.
3. `PrimaryPart` is not required for every static Roblox model, but **this game deliberately requires it** as a stable builder contract for pivot/placement consistency.
4. Studio Mock tests do not establish durable datastore behavior across real servers; run separately against a dedicated test experience.
5. Do not claim that a static Rojo build proves client/server gameplay or UI layout.
