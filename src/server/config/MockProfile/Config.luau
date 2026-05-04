--[[
	**Canonical mock profile path for tests** — use **`UseMockDataService`** + **`MockProfileScenarioId`** here
	instead of patching production profile bootstrap or Workspace attributes (reduces typo / “wrong place” errors).

	Valid ids → **`ScenarioRegistry.KNOWN_IDS`** / **`Scenarios/*.luau`** (e.g. **`default`**, **`zero_summons`**).
]]

return {

	--- **Studio only:** `ProfileService` uses **`ProfileStore.Mock`** (no real DataStore).
	UseMockDataService = true,

	--- Applied after **`Reconcile`** — must match a registered **`Scenarios/`** **`id`**.
	MockProfileScenarioId = "zero_summons",
}
