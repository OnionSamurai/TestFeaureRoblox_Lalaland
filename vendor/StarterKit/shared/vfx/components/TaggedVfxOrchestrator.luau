--!strict
-- Compatibility shim: canonical orchestrator now lives in vfx/VFXcontroller.
return require(script.Parent.Parent:WaitForChild("VFXcontroller"):WaitForChild("TaggedVfxOrchestrator"))
