# ExplainCode — reference example

Canonical example for the `/Excode` voice. Agent should match this structure and depth when explaining similar snippets.

---

**User:** Explain technically what `cam.CFrame = CFrame.lookAt(...)` and `Front.CFrame * lensOffset` do.

---

## What this does

In Roblox, **`Workspace.CurrentCamera`** is the view the player sees. **`CFrame`** is position + rotation together. Assigning **`cam.CFrame`** moves and rotates that view. These lines **copy the rig's aim** (from part **`Front`**) into the real camera each update—the animation moves the part; the script **projects** that into **`CurrentCamera`**.

## Prerequisites (if any)

- **`cam.CameraType = Enum.CameraType.Scriptable`** — otherwise the engine keeps following the player and overwrites your assignment.
- **`Front`** is a **`BasePart`** whose transform updates from animation before this line runs.

## Line by line

```lua
cam.CFrame = CFrame.lookAt(lensPos, lensPos + Front.CFrame.LookVector)
```

- **`lensPos`** — world position where the lens sits (often **`Front.Position`**, or a offset point near it).
- **`Front.CFrame.LookVector`** — world direction the part's **forward** faces (Roblox forward = local **−Z**).
- **`lensPos + Front.CFrame.LookVector`** — a point **1 stud** along that aim ray (a look-at target on the same line of sight).
- **`CFrame.lookAt(at, target)`** — builds a CFrame at **`at`** rotated so the camera looks toward **`target`**.
- **Assignment** — this frame, the player sees from **`lensPos`** along **`Front`**'s aim.

```lua
cam.CFrame = Front.CFrame * lensOffset
```

- **`Front.CFrame`** — full world pose of the marker part (position + rotation).
- **`lensOffset`** — fixed **local** offset from **`Front`** (defined in your contract once).
- **`*`** — apply local offset in part space, then convert to world (attach camera to rig in math, not with a Weld).
- **Result** — camera pose = rig pose plus a constant tweak (e.g. eye slightly behind the marker).

## Two ways / variants

| Approach | You control | Good when |
|----------|-------------|-----------|
| **`lookAt`** | Position + stare direction | **`Front`** is mainly an **aim marker**; lens sits off the part |
| **`Front.CFrame * offset`** | Full glue to part | Camera **rides** the rig; tweak is a fixed local transform |

Both read **`Front` after animation** updated it.

## Where this runs

```lua
-- once
cam.CameraType = Enum.CameraType.Scriptable

-- each frame while cutscene plays
cam.CFrame = Front.CFrame * lensOffset

-- end
cam.CameraType = Enum.CameraType.Custom
```

## Without this

**`Front`** moves in the world but **`CurrentCamera`** still follows the player — cutscene rig animates with no view change.

## Gotcha

If **`Front`** was modeled with the wrong forward axis in Blender, **`LookVector`** aims the wrong way — fix the **rig contract**, not the math.
