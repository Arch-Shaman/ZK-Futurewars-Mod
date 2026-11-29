if not (gadgetHandler:IsSyncedCode()) then
	return
end

function gadget:GetInfo()
	return {
		name      = "Rapid Escalation",
		desc      = "Implements free metal for factories.",
		author    = "Shaman, original idea by SteelBlue",
		date      = "11/26/2026",
		license   = "PD",
		layer     = -2, -- before facplop so we have functions ready for it.
		enabled   = true,  --  loaded by default?
	}
end

local freeMetalUnits = {}
local freeMetalUnitsCount = 0
local unitCosts = {metal = 0, energy = 0}
local on = false

local spSetUnitCosts = Spring.SetUnitCosts
local spGetUnitHealth = Spring.GetUnitHealth
local spSetUnitRulesParam = Spring.SetUnitRulesParam
local spSetUnitHealth = Spring.SetUnitHealth
local IN_LOS = {inlos = true}
local setUnitHealthTable = {health = 0, build = 0}
local freeUnits = {}

local modoptions = Spring.GetModOptions()

local initialFreeMetal = modoptions and modoptions.initial_free_metal or 0
local freeMetalSpeed = modoptions and modoptions.free_metal_speed or 10
local aimetal = modoptions and modoptions.ai_free_metal or 0

local function FreemetalCountsChanged()
	if not on and freeMetalUnitsCount > 0 then
		on = true
		gadgetHandler:UpdateCallIn('AllowUnitBuildStep')
		gadgetHandler:UpdateCallIn('UnitCreated')
		gadgetHandler:UpdateCallIn('UnitFinished')
		gadgetHandler:UpdateCallIn('UnitDestroyed')
	elseif on and freeMetalUnits == 0 then
		on = false
		gadgetHandler:RemoveCallIn('AllowUnitBuildStep')
		gadgetHandler:RemoveCallIn('UnitCreated')
		gadgetHandler:RemoveCallIn('UnitFinished')
		gadgetHandler:RemoveCallIn('UnitDestroyed')
	end
end

function gadget:AllowUnitBuildStep(builderID, builderTeam, unitID, unitDefID, part)
	if (freeMetalUnits[builderID] or freeUnits[unitID]) and part > 0 then
		local health, maxHealth, _, _, unitBuildProgress = spGetUnitHealth(unitID)
		local unitDef = UnitDefs[unitDefID]
		local cost = unitDef.metalCost
		local has = freeMetalUnits[builderID]
		local toDo = part * freeMetalSpeed
		if toDo + unitBuildProgress > 1 then
			toDo = 1 - unitBuildProgress
		end
		local haxBuildProgress = toDo - part
		local use = cost * (haxBuildProgress + part)
		Spring.Echo("Using " .. use .. " free metal.")
		if use > has then
			haxBuildProgress = (has / use) * haxBuildProgress
			use = has
		end
		has = has - use
		if haxBuildProgress > 0 then
			setUnitHealthTable.health = health + (maxHealth * haxBuildProgress)
			setUnitHealthTable.build = unitBuildProgress + haxBuildProgress
			spSetUnitHealth(unitID, setUnitHealthTable)
		end
		if has == 0 then
			freeMetalUnits[freeUnits[unitID]] = nil
			freeUnits[unitID] = nil
			freeMetalUnitsCount = freeMetalUnitsCount - 1
			FreemetalCountsChanged()
			spSetUnitRulesParam(unitID, "freemetal", nil, IN_LOS)
			spSetUnitRulesParam(unitID, "freemetalstart", nil, IN_LOS)
			if part + haxBuildProgress + unitBuildProgress < 1.0 then
				local costs = {metal = cost, energy = cost}
				spSetUnitCosts(unitID, costs)
			end
		else
			freeMetalUnits[builderID] = has - use
			spSetUnitRulesParam(unitID, "freemetal", freeMetalUnits[builderID], IN_LOS)
		end
	end
	return true
end

function GG.SetUnitFreeMetal(unitID, value)
	if not freeMetalUnits[unitID] then
		freeMetalUnitsCount = freeMetalUnitsCount + 1
		FreemetalCountsChanged()
	end
	freeMetalUnits[unitID] = value
	spSetUnitRulesParam(unitID, "freemetal", value, IN_LOS)
	spSetUnitRulesParam(unitID, "freemetalstart", value, IN_LOS)
end

function gadget:UnitCreated(unitID, unitDefID, unitTeam, builderID)
	if freeMetalUnits[builderID] then
		Spring.Echo("Free unit from " .. builderID)
		spSetUnitCosts(unitID, unitCosts)
		freeUnits[unitID] = builderID
	end
end

function gadget:UnitFinished(unitID, unitDefID, unitTeam)
	freeUnits[unitID] = nil
end

function gadget:UnitDestroyed(unitID)
	freeUnits[unitID] = nil
end

function gadget:Initialize()
	local modoptions = Spring.GetModOptions()
	for k, v in pairs(modoptions) do
		Spring.Echo(k .. ", " .. tostring(v))
	end
	aimetal = modoptions and tonumber(modoptions.aimetal) or 0
	initialFreeMetal = modoptions and tonumber(modoptions.initial_free_metal) or 0
	freeMetalSpeed = modoptions and tonumber(modoptions.free_metal_speed) or 10

	Spring.Echo("[Rapid_Escalation]: Starting value: " .. tostring(modoptions.initial_free_metal) .. ", " .. tostring(modoptions.free_metal_speed))
	if initialFreeMetal == 0 and aimetal == 0 then
		gadgetHandler:RemoveGadget()
		Spring.Echo("[Rapid_Escalation]: No free lunches, sorry. Disabling.")
	end
	gadgetHandler:RemoveCallIn('AllowUnitBuildStep')
	gadgetHandler:RemoveCallIn('UnitCreated')
	gadgetHandler:RemoveCallIn('UnitFinished')
	gadgetHandler:RemoveCallIn('UnitDestroyed')
end
