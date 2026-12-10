const ATTRIBUTE = "AscentTowerAnchor"

const TowerAnchor = {}

function TowerAnchor.publish(towerFolder: Instance, spawnLocation: BasePart): ()
	towerFolder:SetAttribute(ATTRIBUTE, spawnLocation.CFrame)
end

function TowerAnchor.of(towerFolder: Instance?): CFrame?
	const value = if towerFolder ~= nil then towerFolder:GetAttribute(ATTRIBUTE) else nil
	return if typeof(value) == "CFrame" then value else nil
end

return TowerAnchor
