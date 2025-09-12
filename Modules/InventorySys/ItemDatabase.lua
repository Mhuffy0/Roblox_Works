local ItemDatabase = {}

ItemDatabase.Items = {
	--["Throw"] = {Type = "Spell", Rarity = "Common"},
}

function ItemDatabase:GetItemData(name)
	return self.Items[name]
end

return ItemDatabase
