--[[
	Plain data shapes for battle hand / energy / per-generator wheels (`generatorId`). No game services.
]]

export type CardDefId = string

export type CardInstance = {
	instanceId: string,
	defId: CardDefId,
	label: string,
	cost: number,
}

export type HandSnapshot = {
	cards: { CardInstance },
	handMax: number,
	seq: number,
}

--- One row in BattleStatePayload.wheels (character pool, summon pet, etc.).
export type GeneratorWheelSnapshot = {
	generatorId: string,
	label: string,
	progress01: number,
	ready: boolean,
}

--- Replicated battle HUD + hand (full snapshot v1).
export type BattleStatePayload = {
	seq: number,
	handMax: number,
	cards: { CardInstance },
	energyCurrent: number,
	energyMax: number,
	--- Absolute server time when the next +1 energy arrives; 0 if energy is full.
	nextEnergyServerTime: number,
	regenPeriod: number,
	wheels: { GeneratorWheelSnapshot },
	--- When present and increments, client may bump draw-wave epoch for stagger.
	drawWave: number?,
}

return {}
