# User Assembly - Vibe Code

Division of work based on **accessibility and capabilities**: User handles Studio/Explorer work (visual interface), AI handles code (file system).

---

## Core Principle: Accessibility-Based Division

**The division is based on what each party can access:**

- **User** = Has access to **Roblox Studio Explorer** and visual interface
  - Can create/modify objects in Workspace
  - Can add tags via CollectionService UI
  - Can configure instances visually
  - Can see and manipulate the hierarchy

- **AI Assistant** = Has access to **file system and code**
  - Can read/write code files
  - Can create modules and scripts
  - Can structure code following best practices
  - **Cannot** access Studio Explorer or visual interface

**We work where we can work best based on our accessibility.**

---

## Work Division

### User Responsibilities: Studio/Explorer Work

The user handles all work that requires **Studio Explorer access**:

- **Tagging objects** via CollectionService UI
  - Adding/removing tags through Studio interface
  - Visual tag management
  
- **Creating/placing objects** in Workspace
  - Using Explorer to create instances
  - Positioning objects visually
  - Setting up object hierarchy in Explorer

- **Instance configuration** via Properties panel
  - Configuring ProximityPrompts
  - Setting properties visually
  - Creating attachments, models, etc.

- **Visual/modeling work**
  - Any work that requires Studio's visual interface
  - Explorer hierarchy management
  - Properties configuration

### AI Assistant Responsibilities: Code Implementation

The AI assistant handles all work that can be done via **file system and code**:

- **Shared modules** (`src/shared/`)
  - Safe utilities that can be shared with clients
  - Constants, helper functions
  - Client-side detection helpers

- **Server modules** (`src/server/` or `ServerPackages/`)
  - Server-only validation logic
  - Server-only state management
  - Business logic and security checks

- **Orchestrator scripts**
  - Server orchestrator: Coordinates server-side logic
  - Client orchestrator: Coordinates client-side logic
  - RemoteEvent setup and handling

- **All Lua/Luau scripting**
  - Module workers (logic)
  - Script orchestrators (coordination)
  - Networking (RemoteEvents)
  - State management

---

## Why This Division Works

### User's Advantage: Studio Explorer Access
- **Can see** the visual hierarchy
- **Can manipulate** objects directly
- **Can configure** properties through UI
- **Can tag** objects via CollectionService interface
- **Cannot** easily write complex code structures

### AI's Advantage: Code File Access
- **Can read/write** code files efficiently
- **Can structure** modules following patterns
- **Can maintain** code organization
- **Can follow** best practices automatically
- **Cannot** access Studio Explorer or visual interface

---

## Workflow

1. **User sets up workspace** in Studio Explorer (tags, objects, hierarchy)
2. **AI creates code** in file system (modules and orchestrators)
3. **User tests** in Studio
4. **AI adjusts code** based on feedback

---

## Key Principle

**Work where you have access:**

- **User = Studio Explorer/Visual Interface** (what only user can access)
- **AI = File System/Code** (what AI can access)

This division ensures:
- Each party works in their area of accessibility
- Maximum efficiency (no fighting for the same resources)
- Clear boundaries based on actual capabilities
- Leverages each party's strengths
