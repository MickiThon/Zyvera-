local zvHudActive = LocalPlayer.state['zyveraHudVisible'] == true
AddStateBagChangeHandler('zyveraHudVisible', nil, function(bag, _, value)
    if bag == 'player:' .. GetPlayerServerId(PlayerId()) then zvHudActive = value == true end
end)
CreateThread(function()
    while true do
        Wait(1500)
        zvHudActive = LocalPlayer.state['zyveraHudVisible'] == true
    end
end)
local hiddenComponents = {
    2,  -- Waffensymbol
    3,  -- Bargeld
    4,  -- MP Bargeld
    6,  -- Fahrzeugname
    7,  -- Gebietsname
    8,  -- Fahrzeugklasse
    9,  -- Strassenname
    13  -- Geldaenderungen
}

local originalHidden=hiddenComponents
local function updateHidden()
    local other={}
    if GetResourceState('qbx_smallresources')=='started' then
        local ok,ids=pcall(function() return exports.qbx_smallresources:GetDisableHudComponents() end)
        if ok and type(ids)=='table' then
            for _,id in ipairs(ids) do other[id]=true end
        end
    end
    hiddenComponents={}
    for _,id in ipairs(originalHidden) do
        if not other[id] then hiddenComponents[#hiddenComponents+1]=id end
    end
end
AddEventHandler('zyvera:refreshHiddenHud',updateHidden)
AddEventHandler('onClientResourceStop',function(r)
    if r=='qbx_smallresources' then hiddenComponents=originalHidden end
end)
AddEventHandler('onClientResourceStart',function(r)
    if r=='qbx_smallresources' then SetTimeout(0,updateHidden) end
end)
CreateThread(function()
    while true do updateHidden() Wait(5000) end
end)
CreateThread(function()
    while true do
        if zvHudActive then

            for i = 1, #hiddenComponents do
                HideHudComponentThisFrame(
                    hiddenComponents[i]
                )
            end

            DisplayAmmoThisFrame(false)

            Wait(0)
        else
            Wait(250)
        end
    end
end)

-- ZYVERA Resmon Paket 2.0

-- ZYVERA Resmon Paket 3.0
