-- Zyvera PD / SD. Clientseitige Anzeige für die beiden Vordersitze.
local cfg = Config.Radar
if not cfg.enabled or not Config.Vehicle.enabled then return end

local models = {}
for _, name in ipairs(cfg.models) do models[joaat(name)] = true end

local current, front, rear
local held, compact = false, false
local lastDisplay

local function roadVehicle(vehicle)
    local class = GetVehicleClass(vehicle)
    return class ~= 13 and class ~= 14 and class ~= 15 and class ~= 16 and class ~= 21
end

local function equipped(vehicle)
    if not roadVehicle(vehicle) then return false end
    if models[GetEntityModel(vehicle)] then return true end
    return Entity(vehicle).state.zyveraLspdFleet == true
end

local function frontSeat(ped, vehicle)
    return GetPedInVehicleSeat(vehicle, -1) == ped or GetPedInVehicleSeat(vehicle, 0) == ped
end

local function canOperate()
    return LocalPlayer.state.zyveraHudVisible == true
        and not IsPauseMenuActive() and not IsNuiFocused() and not IsEntityDead(PlayerPedId())
end

local function display()
    local data = {
        action = 'patrolRadar', visible = true, held = held, compact = compact,
        frontSpeed = front and front.speed, frontPlate = front and front.plate,
        rearSpeed = rear and rear.speed, rearPlate = rear and rear.plate
    }
    if lastDisplay and lastDisplay.held == held and lastDisplay.compact == compact
        and lastDisplay.frontSpeed == data.frontSpeed and lastDisplay.frontPlate == data.frontPlate
        and lastDisplay.rearSpeed == data.rearSpeed and lastDisplay.rearPlate == data.rearPlate then return end
    lastDisplay = data
    SendNUIMessage(data)
end

local function hide()
    if not lastDisplay then return end
    lastDisplay = nil
    SendNUIMessage({action = 'patrolRadar', visible = false})
end

local function stop()
    current, front, rear, held = nil, nil, nil, false
    hide()
end

local function reading(vehicle)
    if not vehicle or not DoesEntityExist(vehicle) then return end
    local plate = (GetVehicleNumberPlateText(vehicle) or ''):match('^%s*(.-)%s*$')
    return {
        speed = math.floor(GetEntitySpeed(vehicle) * 3.6 + 0.5),
        plate = plate ~= '' and plate or '—'
    }
end

-- Fahrzeugachsen statt Kamerablick. Tempo und Kennzeichen stammen vom selben Ziel.
local function scan(vehicle)
    local forward, right, up, origin = GetEntityMatrix(vehicle)
    local nearest, distance = {}, {}
    local limit = cfg.range * cfg.range
    for _, target in ipairs(GetGamePool('CVehicle')) do
        if target ~= vehicle and DoesEntityExist(target) then
            local delta = GetEntityCoords(target) - origin
            local squared = delta.x * delta.x + delta.y * delta.y + delta.z * delta.z
            if squared <= limit then
                local along = delta.x * forward.x + delta.y * forward.y + delta.z * forward.z
                local side = along > 0 and 1 or 2
                local offset = delta.x * right.x + delta.y * right.y + delta.z * right.z
                local height = delta.x * up.x + delta.y * up.y + delta.z * up.z
                if math.abs(along) > 2 and squared < (distance[side] or math.huge)
                    and math.abs(offset) <= math.min(4.5, 1.8 + math.abs(along) * 0.055)
                    and math.abs(height) < 3.5 and roadVehicle(target)
                    and not IsEntityDead(target) and IsEntityVisible(target)
                    and GetPedInVehicleSeat(target, -1) ~= 0
                    and HasEntityClearLosToEntity(vehicle, target, 19) then
                    nearest[side], distance[side] = target, squared
                end
            end
        end
    end
    front, rear = reading(nearest[1]), reading(nearest[2])
    display()
end

local function inCurrentVehicle()
    local ped = PlayerPedId()
    return current and GetVehiclePedIsIn(ped, false) == current
        and frontSeat(ped, current) and not IsEntityDead(ped)
end

RegisterCommand('zyveraradar', function()
    if not canOperate() then return end
    if current then stop() return end
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 or not frontSeat(ped, vehicle) or not equipped(vehicle) then return end
    current = vehicle
    scan(vehicle)
end, false)
RegisterKeyMapping('zyveraradar', 'ZYVERA · Fahrzeugradar ein/aus', 'keyboard', cfg.key)

RegisterCommand('radarfix', function()
    if not inCurrentVehicle() or (not front and not rear) then return end
    held = not held
    if held then display() else scan(current) end
end, false)

RegisterCommand('radarklein', function()
    if not inCurrentVehicle() then return end
    compact = not compact
    display()
end, false)

-- Kamera auf R nur am ausgerüsteten Vordersitz unterdrücken.
CreateThread(function()
    local checked, eligible, refreshAt = 0, false, 0
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        local now = GetGameTimer()
        if vehicle ~= checked or now >= refreshAt then
            checked, refreshAt = vehicle, now + 500
            eligible = vehicle ~= 0 and equipped(vehicle) and frontSeat(ped, vehicle)
        end
        if eligible and cfg.key == 'R' and IsInputDisabled(0) then
            DisableControlAction(0, 80, true)
        end
        if current and (current ~= vehicle or not frontSeat(ped, vehicle) or IsEntityDead(ped)) then
            stop()
        end
        Wait(eligible and 0 or 150)
    end
end)

CreateThread(function()
    while true do
        Wait(cfg.interval)
        if current then
            if not inCurrentVehicle() or not equipped(current) then
                stop()
            elseif LocalPlayer.state.zyveraHudVisible ~= true or IsPauseMenuActive() then
                hide()
            elseif held then
                display()
            else
                scan(current)
            end
        end
    end
end)

AddEventHandler('QBCore:Client:OnPlayerUnload', stop)
AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then stop() end
end)

