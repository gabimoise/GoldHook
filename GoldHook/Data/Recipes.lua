local _, GH = ...
local Data = GH.Data

-- Indexed by rawFishItemID -> list of recipe definitions
-- Recipe schema:
-- {
--     outputItemID = number,
--     outputName   = string (fallback display name before item cache loads),
--     profession   = "Cooking" | "Alchemy",
--     fishCount    = number (raw fish required per craft),
--     yield        = number (average crafted items produced),
--     flavors      = { Classic = true, Forever = true, Retail = true }, -- nil = all flavors
--     reagents     = { { itemID = number, count = number, vendorCost = number } },
--     isCustom     = boolean (optional, user-added via /gh addrecipe)
-- }
Data.RecipesByFish = {}
Data.TrackedItemIDs = {}

function Data:RegisterRecipe(fishItemID, recipe)
    if not fishItemID or not recipe or not recipe.outputItemID then
        return
    end
    recipe.fishItemID = fishItemID
    recipe.fishCount = recipe.fishCount or 1
    recipe.yield = recipe.yield or 1
    recipe.reagents = recipe.reagents or {}

    if not self.RecipesByFish[fishItemID] then
        self.RecipesByFish[fishItemID] = {}
    end

    -- Avoid duplicate registration of same fish -> output pair
    for i, existing in ipairs(self.RecipesByFish[fishItemID]) do
        if existing.outputItemID == recipe.outputItemID then
            self.RecipesByFish[fishItemID][i] = recipe
            self.TrackedItemIDs[fishItemID] = true
            self.TrackedItemIDs[recipe.outputItemID] = true
            return
        end
    end

    table.insert(self.RecipesByFish[fishItemID], recipe)

    self.TrackedItemIDs[fishItemID] = true
    self.TrackedItemIDs[recipe.outputItemID] = true
    for _, r in ipairs(recipe.reagents) do
        if r.itemID then
            self.TrackedItemIDs[r.itemID] = true
        end
    end
end

--- Saves and registers a user-defined recipe (handy for new WoW: Forever or Midnight fish).
function Data:AddCustomRecipe(fishItemID, outputItemID, fishCount, yield, profession)
    if not fishItemID or not outputItemID then
        return false
    end
    local flavor = (GH.Compat.Flavor and GH.Compat.Flavor.name) or "Classic"
    local entry = {
        fishItemID = fishItemID,
        outputItemID = outputItemID,
        outputName = select(1, GH.Compat:GetItemNameAndIcon(outputItemID)) or ("Item #" .. outputItemID),
        profession = profession or "Cooking",
        fishCount = (fishCount and fishCount > 0) and fishCount or 1,
        yield = (yield and yield > 0) and yield or 1,
        flavors = { [flavor] = true },
        isCustom = true,
    }
    if GH.db and GH.db.customRecipes then
        table.insert(GH.db.customRecipes, entry)
    end
    self:RegisterRecipe(fishItemID, entry)
    return true
end

function Data:LoadCustomRecipes()
    if not GH.db or type(GH.db.customRecipes) ~= "table" then
        return
    end
    for _, entry in ipairs(GH.db.customRecipes) do
        if entry.fishItemID and entry.outputItemID then
            self:RegisterRecipe(entry.fishItemID, entry)
        end
    end
end

function Data:GetRecipesForFish(fishItemID, flavorName)
    local list = self.RecipesByFish[fishItemID]
    if not list then
        return nil
    end
    local currentFlavor = flavorName or (GH.Compat.Flavor and GH.Compat.Flavor.name) or "Classic"
    local matching = {}
    for _, recipe in ipairs(list) do
        if not recipe.flavors or recipe.flavors[currentFlavor] then
            table.insert(matching, recipe)
        end
    end
    if #matching == 0 then
        return nil
    end
    return matching
end

--- Returns all recipes applicable to the active game flavor.
function Data:GetAllRecipes(flavorName)
    local currentFlavor = flavorName or (GH.Compat.Flavor and GH.Compat.Flavor.name) or "Classic"
    local result = {}
    for _, list in pairs(self.RecipesByFish) do
        for _, recipe in ipairs(list) do
            if not recipe.flavors or recipe.flavors[currentFlavor] then
                table.insert(result, recipe)
            end
        end
    end
    return result
end

--- Returns a deduplicated list of relevant itemIDs to scan at the Auction House.
function Data:GetScannableItemIDs(flavorName)
    local seen = {}
    local list = {}

    local function add(id)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            table.insert(list, id)
        end
    end

    for _, recipe in ipairs(self:GetAllRecipes(flavorName)) do
        add(recipe.fishItemID)
        add(recipe.outputItemID)
    end

    -- Include any fish/items already caught by the player on this flavor
    if GH.db then
        local stats = GH.DB:GetFlavorStats()
        if stats and stats.zones then
            for _, z in pairs(stats.zones) do
                if z.items then
                    for itemID in pairs(z.items) do
                        add(itemID)
                    end
                end
            end
        end
    end

    local session = GH.Session and GH.Session:GetActive()
    if session and session.items then
        for itemID in pairs(session.items) do
            add(itemID)
        end
    end

    table.sort(list)
    return list
end

function Data:IsTrackedItem(itemID)
    return itemID ~= nil and self.TrackedItemIDs[itemID] == true
end

-- ============================================================================
-- Curated Recipes: Classic Era & WoW: Forever (Level 1-60)
-- ============================================================================
local CLASSIC_AND_FOREVER = { Classic = true, Forever = true }

-- Deviate Fish -> Savory Deviate Delight (+ Mild Spices)
Data:RegisterRecipe(6522, {
    outputItemID = 6657,
    outputName = "Savory Deviate Delight",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 2678, count = 1, vendorCost = 10 }, -- Mild Spices
    },
})

-- Oily Blackmouth -> Blackmouth Oil (2 fish + Empty Vial)
Data:RegisterRecipe(6358, {
    outputItemID = 6370,
    outputName = "Blackmouth Oil",
    profession = "Alchemy",
    fishCount = 2,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3371, count = 1, vendorCost = 4 }, -- Empty Vial
    },
})

-- Firefin Snapper -> Fire Oil (2 fish + Empty Vial)
Data:RegisterRecipe(6359, {
    outputItemID = 6371,
    outputName = "Fire Oil",
    profession = "Alchemy",
    fishCount = 2,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3371, count = 1, vendorCost = 4 }, -- Empty Vial
    },
})

-- Stonescale Eel -> Stonescale Oil (1 eel + Leaded Vial)
Data:RegisterRecipe(13422, {
    outputItemID = 13423,
    outputName = "Stonescale Oil",
    profession = "Alchemy",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3372, count = 1, vendorCost = 40 }, -- Leaded Vial
    },
})

-- Raw Nightfin Snapper -> Nightfin Soup (+ Refreshing Spring Water)
Data:RegisterRecipe(13759, {
    outputItemID = 13931,
    outputName = "Nightfin Soup",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 159, count = 1, vendorCost = 5 },
    },
})

-- Raw Sunscale Salmon -> Poached Sunscale Salmon
Data:RegisterRecipe(13760, {
    outputItemID = 13932,
    outputName = "Poached Sunscale Salmon",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Winter Squid -> Grilled Squid (+ Soothing Spices)
Data:RegisterRecipe(13755, {
    outputItemID = 13928,
    outputName = "Grilled Squid",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3713, count = 1, vendorCost = 160 },
    },
})

-- Raw Summer Bass -> Hot Smoked Bass (+ Hot Spices)
Data:RegisterRecipe(13756, {
    outputItemID = 13929,
    outputName = "Hot Smoked Bass",
    profession = "Cooking",
    fishCount = 1,
    yield = 2,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 2692, count = 2, vendorCost = 40 },
    },
})

-- Raw Glossy Mightfish -> Mightfish Steak (+ Hot Spices + Soothing Spices)
Data:RegisterRecipe(13754, {
    outputItemID = 13934,
    outputName = "Mightfish Steak",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 2692, count = 1, vendorCost = 40 },
        { itemID = 3713, count = 1, vendorCost = 160 },
    },
})

-- Raw Glossy Mightfish -> Cooked Glossy Mightfish (+ Soothing Spices)
Data:RegisterRecipe(13754, {
    outputItemID = 13927,
    outputName = "Cooked Glossy Mightfish",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3713, count = 1, vendorCost = 160 },
    },
})

-- Darkclaw Lobster -> Lobster Stew (+ Refreshing Spring Water)
Data:RegisterRecipe(13888, {
    outputItemID = 13933,
    outputName = "Lobster Stew",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 159, count = 1, vendorCost = 5 },
    },
})

-- Raw Whitescale Salmon -> Baked Salmon (+ Soothing Spices)
Data:RegisterRecipe(13889, {
    outputItemID = 13935,
    outputName = "Baked Salmon",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
    reagents = {
        { itemID = 3713, count = 1, vendorCost = 160 },
    },
})

-- Raw Redgill -> Filet of Redgill
Data:RegisterRecipe(13758, {
    outputItemID = 13930,
    outputName = "Filet of Redgill",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Sagefish -> Smoked Sagefish
Data:RegisterRecipe(21071, {
    outputItemID = 21072,
    outputName = "Smoked Sagefish",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Greater Sagefish -> Sagefish Delight
Data:RegisterRecipe(21153, {
    outputItemID = 21217,
    outputName = "Sagefish Delight",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Spotted Yellowtail -> Spotted Yellowtail
Data:RegisterRecipe(4603, {
    outputItemID = 6887,
    outputName = "Spotted Yellowtail",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Mithril Head Trout -> Mithril Head Trout
Data:RegisterRecipe(8365, {
    outputItemID = 8364,
    outputName = "Mithril Head Trout",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Bristle Whisker Catfish -> Bristle Whisker Catfish
Data:RegisterRecipe(6308, {
    outputItemID = 4593,
    outputName = "Bristle Whisker Catfish",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- Raw Rockscale Cod -> Rockscale Cod
Data:RegisterRecipe(6362, {
    outputItemID = 4594,
    outputName = "Rockscale Cod",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = CLASSIC_AND_FOREVER,
})

-- ============================================================================
-- Retail Starter Recipes (expandable via /gh addrecipe or RegisterRecipe)
-- ============================================================================
local RETAIL_ONLY = { Retail = true }

-- Modern Khaz Algar / Filleting examples
Data:RegisterRecipe(220142, {
    outputItemID = 222738,
    outputName = "Portioned Steak / Fillet",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = RETAIL_ONLY,
})

Data:RegisterRecipe(220145, {
    outputItemID = 222740,
    outputName = "Slum Shark Fillet",
    profession = "Cooking",
    fishCount = 1,
    yield = 2,
    flavors = RETAIL_ONLY,
})

Data:RegisterRecipe(220153, {
    outputItemID = 222741,
    outputName = "Kaheti Slum Shark Dish",
    profession = "Cooking",
    fishCount = 1,
    yield = 1,
    flavors = RETAIL_ONLY,
})
