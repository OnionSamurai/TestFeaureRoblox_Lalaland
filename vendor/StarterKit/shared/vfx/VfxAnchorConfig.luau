--!strict
--[[
	Tag + attribute names for **`TaggedAnchorLookup`** / **`VfxTargetResolver`**.
	Override per game when wiring world entities (NPCs, companions, interactables).
]]

return {
	--- CollectionService tag on world entities that can receive VFX.
	EntityTag = "entity",
	EntityIdAttr = "EntityId",
	EntityScopeAttr = "ScopeId",
	EntityHitPartAttr = "HitPartName",

	--- Optional folder for companion / follower parts (anchorKind `companion`).
	CompanionFolderName = "WorldEntities",
	CompanionTag = "companion",
	CompanionIdAttr = "EntityId",
}
