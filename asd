local function get_unit_imageid(unit_id)
    for i,v in pairs(item_data.Items.Units) do
        if v.ID == unit_id then
            return v.Params.Image
        end
    end
    return false
end

local function get_unit_name(unit_id)
    for i,v in pairs(item_data.Items.Units) do
        if v.ID == unit_id then
            return v.Params.Name
        end
    end
    return false
end

local function generate_unit_tool(unit_id)
    unit_name = get_unit_name(unit_id)
    tool = game:GetService("ReplicatedStorage").Models.Tools["tl_unitplacer_" .. unit_id]:Clone()
    tool.Name = unit_name
    tool.TextureId = "rbxassetid://" .. get_unit_imageid(unit_id)
    return tool
end

local function get_real_inventory_length()
    length = 0
    for _,_ in pairs(datahandler.GetValue("Inventory")) do
        length += 1
    end
    return length - #fakes
end

fake_units = {}

for i,name in pairs(fakes) do
    fake_units["unique_" .. 100000 + i] = {ItemData = {ID = get_unit_id(name)},Amount = 1, IsUnique = true, UniqueOrder = 100000 + i}
end

if not getgenv().original_getvalue_function then
    getgenv().original_getvalue_function = datahandler.GetValue
end

old_func = getgenv().original_getvalue_function
datahandler.GetValue = function(...)
    result = old_func(...)
    args = {...}
    if args[1] == "Inventory" then
        for unit_index,fake_unit in pairs(fake_units) do
            result[unit_index] = fake_unit
        end
    end
    return result
end

rf1 = game.ReplicatedStorage.RemoteFunctions.SetUnitEquipped
rf2 = game:GetService("ReplicatedStorage").RemoteFunctions.TradeAddToOffer
rf3 = game:GetService("ReplicatedStorage").RemoteFunctions.TradeRemoveFromOffer
rf4 = game:GetService("ReplicatedStorage").RemoteFunctions.TradeCloseActive
rf5 = game:GetService("ReplicatedStorage").RemoteFunctions.TradeSetReady

local current_trade_offer = {}
local current_trade_offer_other = {}

old = hookmetamethod(game,"__namecall",function(...)
    args = {...}
    remote = args[1]
    if remote == rf1 and tonumber(string.sub(args[2],8,100)) > 100000 then
        fake_unit = fake_units[args[2]]
        unit_id = fake_unit.ItemData.ID
        unit_name = get_unit_name(unit_id)
        if args[3] == true then
            tool = generate_unit_tool(unit_id)
            tool.Parent = localplayer.Backpack
            fake_unit.Equipped = true
        else
            for _,v in pairs(localplayer.Backpack:GetChildren()) do
                if v.Name == unit_name then
                    v:Destroy()
                    fake_unit.Equipped = false
                end
            end
        end
        return true
    elseif remote == rf2 then
        _,unit_indexes = ...
        inventory = datahandler.GetValue("Inventory")
        if type(unit_indexes) == "table" then
            for _,unit_index in pairs(unit_indexes) do
                current_trade_offer[unit_index] = inventory[unit_index]
            end
        else
            unit_index = unit_indexes
            current_trade_offer[unit_index] = inventory[unit_index]
        end
        return true, current_trade_offer
    elseif remote == rf3 then
        _,unit_indexes = ...
        for _,unit_index in pairs(unit_indexes) do
            current_trade_offer[unit_index] = nil
        end
        return true, current_trade_offer
    elseif remote == rf4 then
        current_trade_offer = {}
        current_trade_offer_other = {}
    elseif remote == rf5 then
        gui_module.ShowMessage("Beware of scams. You will not get any items from this trade.", "warn")
    end
    return old(...)
end)

localplayer.CharacterAdded:Connect(function()
    repeat task.wait() until #localplayer.Backpack:GetChildren() == get_real_inventory_length()
    for _,unit in pairs(fake_units) do
        if unit.Equipped then
            unit_id = unit.ItemData.ID
            tool = generate_unit_tool(unit_id)
            tool.Parent = localplayer.Backpack
        end
    end
end)

offer_signal = game:GetService("ReplicatedStorage").RemoteEvents.TradeUpdateOffer.OnClientEvent
offer_connection = getconnections(offer_signal)[1]
offer_connection:Disable()

local is_player_offer_visible = false
local UserInputService = game:GetService("UserInputService")
UserInputService.InputBegan:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.X then
        if is_player_offer_visible then
            is_player_offer_visible = false
            offer_connection:Fire({{}})
        else
            is_player_offer_visible = true
            offer_connection:Fire(current_trade_offer_other)
        end
    end
end)

offer_signal:Connect(function(offer)
    current_trade_offer_other = offer
    if is_player_offer_visible then
        offer_connection:Fire(offer)
    end
end)
