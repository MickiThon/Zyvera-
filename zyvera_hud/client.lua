local PlayerData = {}
local hudVisible = nil
local playerLoaded = false
local seatbelt = nil

-- ZYVERA V1.0.1 NUI Performance
local lastNuiPayload = {}
local zyConfig6, zyDuty6

local function sendChangedNUI(data)
    local action = data.action
    local previous = lastNuiPayload[action]
    local changed = previous == nil

    if previous then
        for key, value in pairs(data) do
            if previous[key] ~= value then
                changed = true
                break
            end
        end

        if not changed then
            for key in pairs(previous) do
                if data[key] == nil then
                    changed = true
                    break
                end
            end
        end
    end

    if changed then
        lastNuiPayload[action] = data
        SendNUIMessage(data)
    end
end


local function clamp(value, minimum, maximum)
    value = tonumber(value) or minimum
    return math.max(minimum, math.min(maximum, value))
end

local function refreshPlayerData()
    local success, data = pcall(function()
        return exports.qbx_core:GetPlayerData()
    end)

    if success and type(data) == 'table' then
        PlayerData = data
        playerLoaded = data.citizenid ~= nil
    end
end

local function setVisibility(visible)
    if hudVisible == visible then return end

    hudVisible = visible
    lastNuiPayload = {}
    LocalPlayer.state:set(
        'zyveraHudVisible', visible, false
    )

    SendNUIMessage({
        action = 'visibility',
        visible = visible
    })
end

local zvState = {}
local zvKeys={'isLoggedIn','zyveraCharacterMenu','invOpen','zyveraInventoryOpen','hunger','thirst'}
local function zvReadState()
    local state=LocalPlayer.state
    for _,key in ipairs(zvKeys) do zvState[key]=state[key] end
end
for _,field in ipairs(zvKeys) do
    AddStateBagChangeHandler(field,nil,function(bag,key,value)
        if bag=='player:'..GetPlayerServerId(PlayerId()) then zvState[key]=value end
    end)
end
CreateThread(function()
    while true do zvReadState() Wait(2500) end
end)
AddEventHandler('QBCore:Client:OnPlayerLoaded',zvReadState)
local function shouldShowHUD()
    if PlayerData.charinfo and PlayerData.charinfo.species == 'dog' then
        return false
    end
    if not playerLoaded then
        return false
    end

    if Config.HideDuringCharacterMenu
        and zvState.zyveraCharacterMenu then
        return false
    end

    if Config.HideDuringPauseMenu
        and IsPauseMenuActive() then
        return false
    end

    -- Inventare und geskriptete Kameras
    if zvState.invOpen == true then
        return false
    end

    if zvState.zyveraInventoryOpen == true then
        return false
    end

    -- Enhanced: aktive Script-Kamera pruefen
    local renderingCam = GetRenderingCam()

    if renderingCam ~= -1
        and renderingCam ~= 0
        and DoesCamExist(renderingCam)
        and IsCamActive(renderingCam) then
        return false
    end

    if IsScreenFadedOut() then
        return false
    end

    return true
end

-- QBox Spielerdaten

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    refreshPlayerData()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    playerLoaded = false
    PlayerData = {}
    seatbelt = nil
    setVisibility(false)
end)

RegisterNetEvent('QBCore:Player:SetPlayerData', function(data)
    if type(data) == 'table' then
        PlayerData = data
        playerLoaded = data.citizenid ~= nil
    end
end)

-- F2 is a local RP display. Never change health, damage bones or MD treatment state.
local injuries, trackedPed, trackedCitizen, lastHealth = {}, nil, nil, nil
local boneAreas = {}
local function bones(area, ids)
    for _, id in ipairs(ids) do boneAreas[id] = area end
end
bones('head', {0x796E,0x9995,0x5FD4,0x322C})
bones('body', {0x2E28,0xE0FD,0x5C01,0x60F0,0x60F1,0x60F2,0xD003,0x45FC})
bones('leftArm', {0xFCD9,0xB1C5,0xEEEB,0x49D9,0x67F2,0x67F3,0x67F4,0x67F5,0x67F6})
bones('rightArm', {0x29D2,0x9D4D,0x6E5C,0xDEAD,0xE5F2,0xE5F3,0xE5F4,0xE5F5,0xE5F6})
bones('leftLeg', {0xE39F,0xF9BB,0x3779,0x083C})
bones('rightLeg', {0xCA72,0x9000,0xCC4D,0x512D})
local dogModels = {}
for _, name in ipairs({'husky','pug','retriever','rottweiler','shepherd','westy','chop','chop_02','poodle'}) do
    dogModels[joaat('a_c_'..name)] = true
end
local fall = joaat('WEAPON_FALL')

local function resetInjuries()
    injuries, trackedPed, trackedCitizen, lastHealth = {}, nil, nil, nil
end
AddEventHandler('QBCore:Client:OnPlayerUnload', resetInjuries)
AddEventHandler('qbx_core:client:playerLoggedOut', resetInjuries)
for _, event in ipairs({'zyvera_md:recover','zyvera_md:heal'}) do
    RegisterNetEvent(event, function()
        if source == 65535 then resetInjuries() end
    end)
end

local function trackHealth()
    if not playerLoaded or not zvState.isLoggedIn or zvState.zyveraCharacterMenu then
        if trackedPed then resetInjuries() end
        return
    end
    local ped = PlayerPedId()
    if ped == 0 or not DoesEntityExist(ped) then return end
    local health = GetEntityHealth(ped)
    if trackedPed ~= ped or trackedCitizen ~= PlayerData.citizenid then
        resetInjuries()
        trackedPed, trackedCitizen = ped, PlayerData.citizenid
    end
    lastHealth = health
    if #injuries > 0 and health >= GetEntityMaxHealth(ped) then injuries = {} end
end

local function injuryKind(ped, culprit, cause)
    if culprit and culprit ~= 0 and culprit ~= ped and DoesEntityExist(culprit) then
        if IsEntityAPed(culprit) and dogModels[GetEntityModel(culprit)] then return 'Hundebiss' end
        if IsEntityAVehicle(culprit) then return 'Prellung' end
        if IsEntityAPed(culprit) and IsPedInMeleeCombat(culprit) then return 'Prellung' end
    end
    if cause == fall or IsPedFalling(ped) or (IsPedRagdoll(ped) and (culprit == 0 or culprit == ped)) then
        return 'Schürfwunde'
    end
    return 'Wunde'
end

local function recordInjury(area, kind)
    -- Replace the list only on change so sendChangedNUI can skip identical frames.
    local nextList = {{area = area, kind = kind}}
    for _, item in ipairs(injuries) do
        if (item.area ~= area or item.kind ~= kind) and #nextList < 9 then
            nextList[#nextList + 1] = item
        end
    end
    injuries = nextList
end

AddEventHandler('entityDamaged', function(victim, culprit, cause)
    if victim ~= PlayerPedId() or victim ~= trackedPed or trackedCitizen ~= PlayerData.citizenid
        or not lastHealth or not LocalPlayer.state.isLoggedIn or LocalPlayer.state.zyveraCharacterMenu then return end
    local hit, bone = GetPedLastDamageBone(victim)
    local area = hit and boneAreas[bone] or 'unknown'
    local kind = injuryKind(victim, culprit, cause)
    local before, cid = lastHealth, trackedCitizen
    local function confirm()
        if victim ~= trackedPed or trackedCitizen ~= cid or victim ~= PlayerPedId() then return end
        local health = GetEntityHealth(victim)
        if health < before then
            lastHealth = health
            recordInjury(area, kind)
        end
    end
    if GetEntityHealth(victim) < before then confirm() else SetTimeout(0, confirm) end
end)

-- Leben und Schutzweste

local function getHealth(ped)
    local health = GetEntityHealth(ped)
    local maximum = GetEntityMaxHealth(ped)

    if IsEntityDead(ped) then
        return 0
    end

    local base = maximum > 100 and 100 or 0
    local usable = math.max(1, maximum - base)

    return clamp(
        ((health - base) / usable) * 100,
        0, 100
    )
end

local function getArmor(ped)
    return clamp(GetPedArmour(ped), 0, 100)
end

-- Voice System

local voiceState={}
local function refreshVoice()
    local state=LocalPlayer.state
    for _,key in ipairs({'proximity','disableProximity','zyveraVoiceMuted','zyveraVoiceReady'}) do
        voiceState[key]=state[key]
    end
end
for _,key in ipairs({'proximity','disableProximity','zyveraVoiceMuted','zyveraVoiceReady'}) do
    AddStateBagChangeHandler(key,nil,function(bag,k,value)
        if bag=='player:'..GetPlayerServerId(PlayerId()) then voiceState[k]=value end
    end)
end
CreateThread(function()
    while true do refreshVoice() Wait(3000) end
end)
local function getVoice()
    local state=voiceState
    if GetResourceState('pma-voice')~='started' then return 0,0,false,'offline' end
    if state.disableProximity or state.zyveraVoiceMuted then return 0,0,false,'paused' end
    if not state.zyveraVoiceReady then return 0,0,false,'channel' end
    local p=state.proximity
    if type(p)~='table' or not tonumber(p.distance) or p.distance<=0 then return 0,0,false,'range' end
    local talking=NetworkIsPlayerTalking(PlayerId())
    return p.distance,p.index,talking==true or talking==1,'ready'
end

local colors={{40,239,118},{38,217,219},{57,139,255},{255,173,50},{255,53,78}}
local ringUntil,ringDistance,ringMode=0,0,0
local lastRange
local drawRadius8, drawing8
local function showRadius(distance,mode)
    if distance<=0 or not hudVisible or not Config.ShowVoice then return end
    ringUntil,ringDistance,ringMode=GetGameTimer()+3500,distance,mode
    SendNUIMessage({action='voiceRadius',distance=distance,mode=mode})
    if not drawing8 then drawing8=true CreateThread(drawRadius8) end
end
AddEventHandler('pma-voice:setTalkingMode',function(index,distance)
    refreshVoice()
    local _,_,_,status=getVoice()
    if status~='ready' or not colors[index] or type(distance)~='number' then return end
    lastRange=distance
    showRadius(distance,index)
end)
RegisterCommand('sprachradius',function()
    local distance,mode=getVoice()
    showRadius(distance,mode)
end,false)
-- Kreislinie und durchscheinende Fläche, gemessen in echten Spielmetern.
local circle={}
for i=0,80 do
    local a=i*math.pi/40
    circle[i]={math.cos(a),math.sin(a)}
end
drawRadius8=function()
    while ringUntil>GetGameTimer() do
        local left=ringUntil-GetGameTimer()
        if left>0 and hudVisible and not IsPauseMenuActive() then
            local ped=PlayerPedId()
            local pos=GetEntityCoords(ped)
            local car=GetVehiclePedIsIn(ped,false)
            local entity=car~=0 and car or ped
            local height=GetEntityHeightAboveGround(entity)
            local z=(car~=0 and GetEntityCoords(car).z or pos.z)-(height>0.02 and height<2.8 and height or 0.96)+0.06
            local c=colors[ringMode] or colors[3]
            local fade=math.min(1.0,left/550)
            local r=ringDistance
            DrawMarker(1,pos.x,pos.y,z-.07,0.,0.,0.,0.,0.,0.,r*2.,r*2.,.16,
                c[1],c[2],c[3],math.floor(54*fade),false,false,2,false,nil,nil,false)
            local x,y=pos.x+r,pos.y
            local alpha=math.floor(235*fade)
            for i=1,80 do
                local point=circle[i]
                local nx,ny=pos.x+r*point[1],pos.y+r*point[2]
                DrawLine(x,y,z,nx,ny,z,c[1],c[2],c[3],alpha)
                x,y=nx,ny
            end
            Wait(0)
        else Wait(100) end
    end
    drawing8=false
end


RegisterCommand('voicecheck',function()
    local distance,mode,_,status=getVoice()
    local messages={offline='Sprachdienst getrennt.',paused='Umgebungschat pausiert.',channel='Sprachkanal nicht bereit.',range='Kein aktiver Sprechradius.'}
    local function report(text)
        print('[Zyvera Voice] '..text)
        TriggerEvent('ox_lib:notify',{title='Sprachchat',description=text,type='inform'})
    end
    if status~='ready' then return report(messages[status]) end
    showRadius(distance,mode)
    report(('Radius %d m. Sprich jetzt fünf Sekunden mit deiner Sprechtaste.'):format(distance))
    local detected,pressed=false,false
    for i=1,50 do
        Wait(100)
        local _,_,talking,current=getVoice()
        if current~='ready' then return report(messages[current]) end
        detected=detected or talking
        pressed=pressed or IsControlPressed(0,249) or IsDisabledControlPressed(0,249)
    end
    if detected then report('Lokale Sprechaktivität erkannt. Empfang bei einem Mitspieler prüfen.')
    elseif pressed then report('Sprechtaste erkannt, kein Sprachsignal. Mikrofon und Eingabegerät prüfen.')
    else report('Keine Sprechaktivität. Prüfe Sprachchat, Sprechtaste und Eingabegerät.') end
end,false)

-- Solange die Ausdauer voll ist, wecken Sprint und F2 die Anzeige sofort wieder auf.
local zvFullAt,zvEstimated
local function resetCondition5() zvFullAt=nil end
AddEventHandler('zyvera_stamina:dirty5',resetCondition5)
AddEventHandler('onClientResourceStop',function(r)
    if r=='zyvera_stamina' then resetCondition5() end
end)
AddEventHandler('QBCore:Client:OnPlayerUnload',resetCondition5)
local function queryCondition5()
    return exports.zyvera_stamina:GetCondition('zv5')
end
local function readCondition5()
    local now=GetGameTimer()
    if zvFullAt and ((now-zvFullAt)&0xffffffff)<3000 then
        return true,100,'ready',zvEstimated,false
    end
    local ok,v,phase,estimated,detail,points,earned,metres,ready=pcall(queryCondition5)
    if ok and ready==true and v==100 and phase=='ready' and not detail then
        zvFullAt,zvEstimated=now,estimated
    else
        zvFullAt=nil
    end
    return ok,v,phase,estimated,detail,points,earned,metres
end
CreateThread(function()
    Wait(1500)
    refreshPlayerData()

    zyConfig6 = {
        action = 'config',
        armorAnimation = Config.ArmorAnimation,
        healthAnimation = Config.HealthAnimation,
        serverName = Config.ServerName,
        serverSubtitle = Config.ServerSubtitle,
        showCash = Config.ShowCash,
        showHealth = Config.ShowHealth,
        showArmor = Config.ShowArmor,
        showHunger = Config.ShowHunger,
        showThirst = Config.ShowThirst,
        showVoice = Config.ShowVoice,
        damageFlash = Config.DamageFlash,
        colors = Config.Colors,
        vehicle = Config.Vehicle
    }
    SendNUIMessage(zyConfig6)

    while true do
        trackHealth()
        local visible = shouldShowHUD()
        setVisibility(visible)

        -- The dog has its own health HUD. Share the sprint gauge and F2 view only.
        local dog = playerLoaded and PlayerData.charinfo and PlayerData.charinfo.species == 'dog'
            and zvState.isLoggedIn and not zvState.zyveraCharacterMenu
            and not IsPauseMenuActive() and not IsScreenFadedOut()
        local condition = {action='condition', show=false}
        if (visible or dog) and (zvFullAt or GetResourceState('zyvera_stamina') == 'started') then
            local ok, value, phase, estimated, show, points, daily, metres = readCondition5()
            if ok and type(value)=='number' then
                condition.show,condition.dog = true,dog == true
                condition.value,condition.phase,condition.estimated = value,phase,estimated
                if show and not IsNuiFocused() then
                    local ped = PlayerPedId()
                    condition.detail = true
                    condition.points,condition.daily,condition.metres = points,daily,metres
                    condition.health = math.floor((dog and (IsEntityDead(ped) and 0 or
                        100 * GetEntityHealth(ped) / math.max(1,GetEntityMaxHealth(ped))) or getHealth(ped))+0.5)
                    condition.injuries = injuries
                    condition.hurt = GetEntityHealth(ped) < GetEntityMaxHealth(ped)
                end
            end
        end
        sendChangedNUI(condition)

        if visible then
            local ped = PlayerPedId()
            local metadata = PlayerData.metadata or {}
            local money = PlayerData.money or {}

            local hunger = zvState.hunger
            local thirst = zvState.thirst

            if hunger == nil then
                hunger = metadata.hunger
            end

            if thirst == nil then
                thirst = metadata.thirst
            end

            local distance, mode, talking, voiceStatus = getVoice()
            if lastRange and lastRange~=distance then showRadius(distance,mode) end
            lastRange=distance
            if distance==0 then ringUntil=0 end

            sendChangedNUI({
                action = 'player',

                health = math.floor(getHealth(ped) + 0.5),
                armor = getArmor(ped),

                hunger = hunger,
                thirst = thirst,

                cash = money.cash,

                voiceStatus = voiceStatus,
                voiceRange = distance,
                voiceMode = mode,
                voiceModes = 5,
                talking = talking
            })
        end

        Wait((visible or dog) and Config.UpdateInterval or math.max(Config.UpdateInterval,350))
    end
end)

-- Spielerdaten regelmaessig aktualisieren

CreateThread(function()
    while true do
        refreshPlayerData()
        Wait(playerLoaded and 10000 or 2000)
    end
end)

-- Schnittstelle fuer das Gurtsystem

exports('SetSeatbelt', function(value)
    if type(value) == 'boolean' then
        seatbelt = value
    else
        seatbelt = nil
    end
end)

-- Strassenname und Stadtgebiet

local zvStreet,zvZone,zvAt,zvPosition
local function getLocation(ped)
    local now=GetGameTimer()
    local coords=GetEntityCoords(ped)
    if zvAt and ((now-zvAt)&0xffffffff)<500 and #(coords-zvPosition)<10.0 then
        return zvStreet,zvZone
    end

    local streetHash = GetStreetNameAtCoord(
        coords.x, coords.y, coords.z
    )

    local street = GetStreetNameFromHashKey(
        streetHash
    )

    local zone = GetLabelText(
        GetNameOfZone(coords.x, coords.y, coords.z)
    )

    if zone == 'NULL' then
        zone = ''
    end

    zvAt,zvPosition,zvStreet,zvZone=now,coords,street,zone
    return street, zone
end

-- ZY_MAP_ON_FOOT_1
local mapAt, mapVehicle
function ZyveraHudMapPanel(show)
    if not show then
        if mapAt ~= nil then
            mapAt, mapVehicle = nil, nil
            sendChangedNUI({action='zyMapPanel',visible=false})
        end
        return
    end
    local now = GetGameTimer()
    if mapAt and ((now-mapAt) & 0xffffffff) < (mapVehicle and 200 or 500) then return end
    local ped = PlayerPedId()
    mapAt, mapVehicle = now, IsPedInAnyVehicle(ped,false)
    local street, zone = getLocation(ped)
    sendChangedNUI({action='zyMapPanel',visible=true,street=street or '',zone=zone or ''})
end

-- Fahrzeug HUD

CreateThread(function()
    local lastVehicle = 0
    local emergencyModels = {}
    local model
    for _, name in ipairs(Config.EmergencyModels or {}) do
        emergencyModels[joaat(name)] = true
    end

    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)

        if vehicle ~= lastVehicle then
            seatbelt = nil
            lastVehicle = vehicle
            model = vehicle ~= 0 and GetEntityModel(vehicle) or nil
        end

        local visible = hudVisible
            and Config.Vehicle.enabled
            and vehicle ~= 0

        if visible then
            local speed = GetEntitySpeed(vehicle) * 3.6
            local engine = GetIsVehicleEngineRunning(vehicle)
            local lock = GetVehicleDoorLockStatus(vehicle)
            local gear = GetVehicleCurrentGear(vehicle)

            local _, lights, highbeams =
                GetVehicleLightsState(vehicle)


            local beltStatus = nil
            local vehicleClass = GetVehicleClass(vehicle)

            -- nil = kein Symbol, false = aus, true = an. Ton und Abblendlicht sind unabhängig.
            local emergencyLights
            if Config.Vehicle.showEmergencyLights ~= false then
                local siren = IsVehicleSirenOn(vehicle)
                local active = siren == true or siren == 1
                -- Auch zusätzliche Modelle nach dem ersten Einschalten erkennen.
                if active then emergencyModels[model] = true end
                if vehicleClass == 18 or emergencyModels[model] then
                    emergencyLights = active
                end
            end

            if GetResourceState('qbx_seatbelt') == 'started'
                and vehicleClass ~= 8
                and vehicleClass ~= 13
                and vehicleClass ~= 14
                and vehicleClass ~= 15
                and vehicleClass ~= 16
                and vehicleClass ~= 21 then

                beltStatus =
                    LocalPlayer.state.seatbelt == true
                    or LocalPlayer.state.harness == true
            end

            local gearText = tostring(gear)

            if gear == 0 then
                local movement =
                    GetEntitySpeedVector(vehicle, true)

                if movement.y < -0.5 then
                    gearText = 'R'
                else
                    gearText = 'N'
                end
            end

            sendChangedNUI({
                action = 'vehicle',
                visible = true,

                speed = math.floor(speed + 0.5),
                rpm = engine
                    and math.floor(clamp(GetVehicleCurrentRpm(vehicle), 0, 1) * 24 + 0.5) / 24
                    or 0,

                fuel = math.floor(clamp(
                    GetVehicleFuelLevel(vehicle),
                    0, 100
                ) + 0.5),
                gear = gearText,

                locked = lock >= 2 and lock ~= 7,
                engine = engine,

                lights = lights == true
                    or lights == 1
                    or highbeams == true
                    or highbeams == 1,

                emergencyLights = emergencyLights,
                seatbelt = beltStatus,

                cruiseActive =
                    LocalPlayer.state.zyveraCruiseActive == true
                    and LocalPlayer.state.zyveraCruiseVehicle == vehicle
                    and GetPedInVehicleSeat(vehicle, -1) == ped,

                cruiseSpeed =
                    LocalPlayer.state.zyveraCruiseSpeed or 0,

            })

            Wait(Config.VehicleUpdateInterval)
        else
            if not lastNuiPayload.vehicle or lastNuiPayload.vehicle.visible~=false then
                sendChangedNUI({action='vehicle',visible=false})
            end
            Wait(300)
        end
    end
end)

-- Aufraeumen beim Ressourcenstopp

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end

    LocalPlayer.state:set(
        'zyveraHudVisible', false, false
    )

    lastNuiPayload = {}

    SendNUIMessage({
        action = 'visibility',
        visible = false
    })
end)


-- Dienst-Anzeige nur im aktiven Brinks-Dienst
CreateThread(function()
    local lastText, lastActive = nil, nil
    while true do
        local job = playerLoaded and PlayerData.job or nil
        local active = (job and job.name == 'brinks' and job.onduty == true) and true or false
        local text = active and ('IM DIENST' .. (job.label and (' · ' .. tostring(job.label)) or '')) or ''
        if text ~= lastText or active ~= lastActive then
            lastText, lastActive = text, active
            zyDuty6 = { action = 'duty', text = text, active = active }
            SendNUIMessage(zyDuty6)
        end
        Wait(2000)
    end
end)

-- ZYVERA Resmon Paket 2.0

-- ZYVERA Resmon Paket 3.0

-- ZYVERA Resmon Paket 4.0

-- ZYVERA Resmon Paket 5.0 (in V8)

-- ZYVERA Resmon Paket 8.0

-- ZY_HUD_VIEWPORT_6
-- Den letzten Stand nach einem verspäteten Start der Browseroberfläche erneut senden.
RegisterNUICallback('zyHudSync6', function(_, reply)
    if zyConfig6 then SendNUIMessage(zyConfig6) end
    SendNUIMessage({action='visibility',visible=hudVisible == true})
    for _,key in ipairs({'player','condition','vehicle','zyMapPanel'}) do
        local msg = lastNuiPayload[key]
        if msg and (hudVisible or key == 'condition') then SendNUIMessage(msg) end
    end
    if zyDuty6 then SendNUIMessage(zyDuty6) end
    reply({ok=true})
end)
