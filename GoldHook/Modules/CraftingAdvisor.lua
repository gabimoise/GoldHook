local _, GH = ...
local Crafting = GH.Crafting

--- Evaluates all known Cooking / Alchemy recipes for a given raw fish itemID.
-- Compares selling raw on the AH (after AH cut) vs crafting and selling the output (after AH cut & extra reagent costs).
-- @return bestAdvice (table|nil)
function Crafting:GetBestAdviceForFish(fishItemID, fishLink)
    local recipes = GH.Data:GetRecipesForFish(fishItemID)
    if not recipes then
        return nil
    end

    local ahCut = (GH.db and GH.db.settings and GH.db.settings.ahCutPercent) or 0.05
    local rawPrice, rawSource = GH.Economy:GetItemPrice(fishItemID, fishLink)
    local rawNetValue = (rawSource == "VENDOR") and rawPrice or (rawPrice * (1 - ahCut))

    local best = nil

    for _, recipe in ipairs(recipes) do
        local outputPrice, outputSource = GH.Economy:GetItemPrice(recipe.outputItemID)
        if outputPrice and outputPrice > 0 then
            local extraReagentCost = 0
            for _, reagent in ipairs(recipe.reagents) do
                local rPrice = 0
                if reagent.vendorCost and reagent.vendorCost > 0 then
                    rPrice = reagent.vendorCost
                elseif reagent.itemID then
                    rPrice = GH.Economy:GetItemPrice(reagent.itemID)
                end
                extraReagentCost = extraReagentCost + (rPrice * (reagent.count or 1))
            end

            local outputNetRevenue = (outputSource == "VENDOR")
                and (outputPrice * recipe.yield)
                or (outputPrice * recipe.yield * (1 - ahCut))

            local craftedValuePerFish = (outputNetRevenue - extraReagentCost) / recipe.fishCount
            local netProfitPerFish = craftedValuePerFish - rawNetValue
            local marginPct = (rawNetValue > 0) and ((netProfitPerFish / rawNetValue) * 100) or 0

            local resolvedName = select(1, GH.Compat:GetItemNameAndIcon(recipe.outputItemID)) or recipe.outputName

            if not best or netProfitPerFish > best.netProfitPerFish then
                best = {
                    recipe = recipe,
                    outputItemID = recipe.outputItemID,
                    outputName = resolvedName,
                    profession = recipe.profession,
                    rawPrice = rawPrice,
                    rawSource = rawSource,
                    outputPrice = outputPrice,
                    outputSource = outputSource,
                    extraReagentCost = extraReagentCost,
                    craftedValuePerFish = craftedValuePerFish,
                    netProfitPerFish = netProfitPerFish,
                    marginPct = marginPct,
                    recommendCraft = netProfitPerFish > 0,
                }
            end
        end
    end

    return best
end

--- Evaluates every registered recipe for the active flavor, sorted by net profit per fish descending.
function Crafting:GetAllRecipeEvaluations(flavorName)
    local recipes = GH.Data:GetAllRecipes(flavorName)
    local ahCut = (GH.db and GH.db.settings and GH.db.settings.ahCutPercent) or 0.05
    local rows = {}

    for _, recipe in ipairs(recipes) do
        local rawPrice, rawSource = GH.Economy:GetItemPrice(recipe.fishItemID)
        local outputPrice, outputSource = GH.Economy:GetItemPrice(recipe.outputItemID)

        local extraReagentCost = 0
        for _, reagent in ipairs(recipe.reagents) do
            local rPrice = 0
            if reagent.vendorCost and reagent.vendorCost > 0 then
                rPrice = reagent.vendorCost
            elseif reagent.itemID then
                rPrice = GH.Economy:GetItemPrice(reagent.itemID)
            end
            extraReagentCost = extraReagentCost + (rPrice * (reagent.count or 1))
        end

        local hasPrices = (rawPrice > 0 and outputPrice > 0)
        local rawNetValue = (rawSource == "VENDOR") and rawPrice or (rawPrice * (1 - ahCut))
        local outputNetRevenue = (outputSource == "VENDOR")
            and (outputPrice * recipe.yield)
            or (outputPrice * recipe.yield * (1 - ahCut))
        local craftedValuePerFish = hasPrices and ((outputNetRevenue - extraReagentCost) / recipe.fishCount) or 0
        local netProfitPerFish = hasPrices and (craftedValuePerFish - rawNetValue) or 0
        local marginPct = (hasPrices and rawNetValue > 0) and ((netProfitPerFish / rawNetValue) * 100) or 0

        local fishName = select(1, GH.Compat:GetItemNameAndIcon(recipe.fishItemID)) or ("Fish #" .. recipe.fishItemID)
        local outputName = select(1, GH.Compat:GetItemNameAndIcon(recipe.outputItemID)) or recipe.outputName

        table.insert(rows, {
            recipe = recipe,
            fishItemID = recipe.fishItemID,
            fishName = fishName,
            outputItemID = recipe.outputItemID,
            outputName = outputName,
            profession = recipe.profession,
            rawPrice = rawPrice,
            rawSource = rawSource,
            outputPrice = outputPrice,
            outputSource = outputSource,
            extraReagentCost = extraReagentCost,
            craftedValuePerFish = craftedValuePerFish,
            netProfitPerFish = netProfitPerFish,
            marginPct = marginPct,
            hasPrices = hasPrices,
            recommendCraft = hasPrices and (netProfitPerFish > 0),
        })
    end

    table.sort(rows, function(a, b)
        if a.hasPrices ~= b.hasPrices then
            return a.hasPrices
        end
        if a.netProfitPerFish ~= b.netProfitPerFish then
            return a.netProfitPerFish > b.netProfitPerFish
        end
        return a.outputName < b.outputName
    end)

    return rows
end
