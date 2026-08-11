# Module Organization Security Patterns

> **Agents:** `@shared-vs-server-security` — placement checklist; `@exploit-checklist` — full exploit audit; this doc is canonical detail.

Best practices for organizing modules between shared (`src/shared`) and server-only (`src/server`/`ServerPackages`) to prevent security vulnerabilities.

---

## Critical Security Rule

**Anything in `src/shared` (ReplicatedStorage) is visible to clients.** They can read the code, understand validation logic, and potentially exploit it.

**Always assume clients can see and modify shared code.**

---

## When to Use Shared Modules (`src/shared`)

### ✅ Safe to Share

#### 1. Constants and Configuration
```lua
-- ✅ SAFE: No security implications
BoxCollection.BOX_IDS = {
    BoxA = "BoxA",
    BoxB = "BoxB",
}

BoxCollection.COLLECTION_RANGE = 5
```

#### 2. Pure Helper Functions
```lua
-- ✅ SAFE: Pure functions, no state or validation
function BoxCollection.getBoxPosition(boxId)
    local box = workspace:FindFirstChild(boxId)
    return box and box.Position or nil
end

function BoxCollection.calculateDistance(pos1, pos2)
    return (pos1 - pos2).Magnitude
end
```

#### 3. Client-Side Detection (Server Validates Anyway)
```lua
-- ✅ SAFE: Client needs this for UX, but server re-validates
function BoxCollection.isPlayerTouching(player, box)
    local character = player.Character
    if not character then return false end
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return false end
    local distance = (humanoidRootPart.Position - box.Position).Magnitude
    return distance < 5
end
```

#### 4. UI/Visual Helpers
```lua
-- ✅ SAFE: Client-side UI logic
function BoxCollection.formatBoxName(boxId)
    return "Collect " .. boxId
end
```

---

## When to Use Server-Only Modules (`src/server` or `ServerPackages`)

### ❌ Never Share These

#### 1. Validation Logic
```lua
-- ❌ SECURITY RISK: Client can see validation rules and try to bypass
function BoxCollection.validateBox(boxId)
    -- Client can read this and understand how to exploit it
    local box = workspace:FindFirstChild(boxId)
    if not box then return false end
    -- Check permissions, cooldowns, etc.
    return true, box
end

-- ✅ SECURE: Keep in server-only module
-- ServerPackages/BoxCollectionServer/BoxCollectionServer.luau
function BoxCollectionServer.validateBox(boxId, player)
    -- Hidden from clients
    -- Can check permissions, cooldowns, state, etc.
end
```

#### 2. State Management
```lua
-- ❌ SECURITY RISK: Client can see state structure
function BoxCollection.updateBoxState(boxId, playerId)
    boxesState.collected[boxId] = { playerId = playerId }
end

-- ✅ SECURE: Server-only state management
-- Server maintains state, clients only receive updates via remotes
```

#### 3. Business Logic and Rules
```lua
-- ❌ SECURITY RISK: Client can see game rules
function BoxCollection.canPlayerCollect(player, boxId)
    -- Check level, permissions, cooldowns
    if player.Level < 5 then return false end
    if isOnCooldown(player) then return false end
    return true
end

-- ✅ SECURE: Server-only business logic
```

#### 4. Server Authority Actions
```lua
-- ❌ SECURITY RISK: Client can see how collection works
function BoxCollection.collectBox(box, player)
    box.Parent = player.Character.RightHand
    -- Client could try to replicate this
end

-- ✅ SECURE: Server-only collection logic
```

---

## Recommended Structure

```
src/
├── shared/
│   └── BoxCollection/
│       ├── init.luau
│       └── BoxCollection.luau          ← Safe utilities only
│           - BOX_IDS (constants)
│           - isPlayerTouching() (client detection)
│           - getBoxPosition() (helper)
│           - formatBoxName() (UI helper)
│
└── server/
    └── BoxCollection/
        ├── init.luau
        └── BoxCollectionServer.luau    ← Server-only logic
            - validateBox() (with security checks)
            - collectBox() (server authority)
            - canPlayerCollect() (permissions)
            - updateBoxState() (state management)
```

---

## Security Principles

### 1. Never Trust Client Validation

```lua
-- ❌ BAD: Client validates, server trusts it
-- Client:
if BoxCollection.validateBox(boxId) then  -- Client can bypass!
    collectBoxRemote:FireServer(boxId)
end

-- ✅ GOOD: Server always validates
-- Client:
collectBoxRemote:FireServer(boxId)  -- Just request

-- Server:
local isValid = BoxCollectionServer.validateBox(boxId, player)  -- Server validates
```

### 2. Server is Always Authoritative

- Client can request actions
- Server validates all requests
- Server performs all state changes
- Server broadcasts results to clients

### 3. Share Only What's Safe

| Logic Type | Share? | Reason |
|------------|--------|--------|
| Constants | ✅ Yes | No security risk |
| Helper functions | ✅ Yes | Pure functions, no state |
| Client detection | ✅ Yes | Client needs it, server validates |
| Validation rules | ❌ No | Security risk |
| State updates | ❌ No | Server authority |
| Business logic | ❌ No | Exploit risk |
| Permissions/cooldowns | ❌ No | Security risk |

---

## Example: Box Collection

### Shared Module (Safe)
```lua
-- src/shared/BoxCollection/BoxCollection.luau
local BoxCollection = {}

-- Constants (safe)
BoxCollection.BOX_IDS = {
    BoxA = "BoxA",
    BoxB = "BoxB",
}

-- Client detection (safe - server validates anyway)
function BoxCollection.isPlayerTouching(player, box)
    local character = player.Character
    if not character then return false end
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return false end
    local distance = (humanoidRootPart.Position - box.Position).Magnitude
    return distance < 5
end

-- Helper (safe)
function BoxCollection.getBoxPosition(boxId)
    local box = workspace:FindFirstChild(boxId)
    return box and box.Position or nil
end

return BoxCollection
```

### Server Module (Secure)
```lua
-- src/server/BoxCollection/BoxCollectionServer.luau
local BoxCollectionServer = {}

-- Server-only validation (hidden from clients)
function BoxCollectionServer.validateBox(boxId, player)
    local box = workspace:FindFirstChild(boxId)
    if not box then
        return false, "Box does not exist"
    end
    
    -- Check state (server-only)
    local boxesState = getBoxesState()
    if boxesState.collected[boxId] then
        return false, "Box already collected"
    end
    
    -- Check permissions (server-only)
    if not BoxCollectionServer.canPlayerCollect(player, boxId) then
        return false, "Player cannot collect this box"
    end
    
    return true, box
end

-- Server-only collection (authoritative)
function BoxCollectionServer.collectBox(box, player)
    local character = player.Character or player.CharacterAdded:Wait()
    local rightHand = character:FindFirstChild("RightHand")
        or character:FindFirstChild("Right Arm")
    
    if not rightHand then
        return false, "Character hand not found"
    end
    
    -- Server authority: Only server can actually collect
    box.Parent = rightHand
    box.CFrame = rightHand.CFrame
    
    -- Update server state
    updateBoxesState(box.Name, player.UserId)
    
    return true, "Box collected"
end

return BoxCollectionServer
```

---

## Common Mistakes

### ❌ Mistake 1: Sharing Validation Logic
```lua
-- ❌ BAD: Client can see and bypass validation
-- src/shared/BoxCollection/BoxCollection.luau
function BoxCollection.validateBox(boxId, player)
    if player.Level < 5 then return false end  -- Client can see this!
    return true
end
```

### ❌ Mistake 2: Trusting Client-Side Checks
```lua
-- ❌ BAD: Client checks, server trusts it
-- Client:
if BoxCollection.canCollect(player, boxId) then
    collectBoxRemote:FireServer(boxId)  -- Server might trust this
end
```

### ❌ Mistake 3: Exposing State Structure
```lua
-- ❌ BAD: Client can see state structure
-- src/shared/BoxCollection/BoxCollection.luau
BoxCollection.boxesState = {
    collected = {},  -- Client can see this structure
}
```

---

## Best Practices Summary

1. **Share constants and pure helpers** - No security risk
2. **Share client detection** - Client needs it, server validates anyway
3. **Keep validation server-only** - Prevent exploits
4. **Keep state management server-only** - Server authority
5. **Keep business logic server-only** - Prevent rule exploitation
6. **Always validate on server** - Never trust client validation
7. **Use server-only modules for sensitive code** - Hide from clients

---

## Quick Reference

**Put in `src/shared`:**
- ✅ Constants
- ✅ Pure helper functions
- ✅ Client-side detection/UI helpers
- ✅ Formatting/display functions

**Put in `src/server` or `ServerPackages`:**
- ❌ Validation logic
- ❌ State management
- ❌ Business rules
- ❌ Permissions/cooldowns
- ❌ Server authority actions

---

*Remember: If you're unsure whether to share something, keep it server-only. You can always move safe code to shared later, but you can't un-expose sensitive code once it's shared.*
