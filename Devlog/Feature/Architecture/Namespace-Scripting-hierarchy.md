# Namespace & Scripting Hierarchy

When a feature (e.g. **Ice Slide**) groups all its components inside one folder, that structure has standard names in programming:

- **Feature folder / feature-based structure** — Code is organized by feature instead of by technical layer. The top-level folder is the feature; the files inside are that feature’s components (e.g. GroundDetection, IceMovement, MovementMode, SurfaceTag, init).

- **Module or package** — The folder is a single unit (module/package) with one entry point (e.g. `init.luau`). In Roblox/Luau, “module” is the usual term for a folder you `require` that returns an API.

- **Namespace** — The folder name acts as a namespace (e.g. `IceSlide.GroundDetection`, `IceSlide.MovementMode`), so names don’t collide and ownership is clear.

- **Encapsulation / high cohesion** — **Encapsulation**: the feature’s logic and data live inside that unit. **High cohesion**: everything in the folder serves one purpose (the feature).

In practice, this kind of hierarchy is often called a **feature folder** or **feature module**: one feature at the top level, with its components as sibling scripts inside it.
