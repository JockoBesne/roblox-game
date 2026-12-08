-- Tests de Shared.BonusData : chaque bonus est complet et affichable.
return function(t)
	local BonusData = require(game:GetService("ReplicatedStorage").Shared.BonusData)
	local Texts = require(game:GetService("ReplicatedStorage").Shared.Texts)
	local expect = t.expect

	t.test("chaque bonus a un id unique, un nom, une description et une rareté connue", function()
		local seen = {}
		for _, bonus in BonusData.list do
			expect.truthy(bonus.id ~= "" and not seen[bonus.id])
			seen[bonus.id] = true
			expect.truthy(bonus.name ~= "")
			expect.truthy(bonus.description ~= "")
			expect.truthy(BonusData.rarityWeights[bonus.rarity])
			expect.truthy(BonusData.rarityColors[bonus.rarity])
			expect.truthy(Texts.Rarity[bonus.rarity])
			expect.equal(BonusData.byId[bonus.id], bonus)
		end
	end)

	t.test("les 5 bonus du prototype sont là", function()
		for _, id in { "LightFeet", "FastDash", "PiggyBank", "ExtraLife", "BubbleShield" } do
			expect.truthy(BonusData.byId[id])
		end
	end)
end
