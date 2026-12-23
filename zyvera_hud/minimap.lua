-- ZY_MINIMAP_RANGE_100_V1
local setRangeActive
do
    local radius = 100.0
    local limit = radius * radius
    local active, tracked, cursor, pass = false, {}, 0, 0
    local lastCount, burst, lastPoll, lastTick, lastX, lastY, failed
    local spriteCount = 1024
    -- Häufige Zyvera-Symbole beim Einblenden und bei neuen Markierungen zuerst prüfen.
    local priority = {1,8,40,52,60,61,68,71,72,75,102,108,141,161,198,225,251,280,
        319,326,356,357,359,360,361,366,408,410,475,477,478,487,498}

    local function restore(id, item)
        if item.mask and DoesBlipExist(id) and GetBlipInfoIdDisplay(id) == item.mask then
            SetBlipDisplay(id, item.original)
        end
        item.mask, item.original = nil, nil
    end

    local function update(id, item, here, player, now)
        if not DoesBlipExist(id) then
            tracked[id] = nil
            return
        end
        if id == player then
            restore(id, item)
            return
        end
        local p
        if item.attached then
            local entity = GetBlipInfoIdEntityIndex(id)
            if entity and entity ~= 0 and DoesEntityExist(entity) then
                p = GetEntityCoords(entity)
            end
        end
        p = p or GetBlipInfoIdCoord(id)
        local dx, dy = p.x - here.x, p.y - here.y
        local d2 = dx*dx + dy*dy
        item.farAt = nil
        if d2 <= limit then
            if item.mask then restore(id, item) end
            return
        end

        -- Modus 3 bleibt für die große Karte und das Zyvera-ESC-Menü lesbar.
        -- Reine Minimap-Symbole (5/9) dürfen dort nicht neu auftauchen.
        local mode = GetBlipInfoIdDisplay(id)
        if mode ~= item.mask then
            item.original, item.mask = nil, nil
            if mode == 5 or mode == 9 then
                item.mask = 0
            elseif mode == 2 or mode == 4 or mode == 6 or mode == 8 or mode >= 10 then
                item.mask = 3
            end
            if item.mask then
                item.original = mode
                SetBlipDisplay(id, item.mask)
            end
        end
        if d2 > 200.0*200.0 and item.mask and not item.attached then
            item.farAt = now
        end
    end

    local function discover(sprite, here, player, now)
        pass = pass + 1
        local id = GetFirstBlipInfoId(sprite)
        while id and id ~= 0 and DoesBlipExist(id) do
            local item = tracked[id]
            if item and item.pass == pass then break end
            if not item then
                local kind = GetBlipInfoIdType(id)
                item = {attached = kind == 1 or kind == 2 or kind == 3}
                tracked[id] = item
                update(id, item, here, player, now)
            end
            item.pass = pass
            id = GetNextBlipInfoId(sprite)
        end
    end

    local function tick()
        local now, ped = GetGameTimer(), PlayerPedId()
        local here, player = GetEntityCoords(ped), GetMainPlayerBlipId()
        local delay = IsPedInAnyVehicle(ped, false) and 50 or 100
        if not lastPoll or ((now-lastPoll) & 0xffffffff) >= 100 then
            local n = GetNumberOfActiveBlips()
            lastPoll = now
            if n ~= lastCount then
                lastCount, burst = n, spriteCount
                for _, sprite in ipairs(priority) do discover(sprite, here, player, now) end
            end
        end
        -- Die Suche auf mehrere Frames verteilen. Auch ein Austausch bei gleicher
        -- Symbolanzahl wird vom fortlaufenden Durchlauf gefunden.
        local batch = burst > 0 and 64 or (delay == 50 and 16 or 32)
        for i = 1, batch do
            discover(cursor, here, player, now)
            cursor = (cursor+1) % spriteCount
        end
        burst = math.max(0, burst-batch)
        if not lastTick or ((now-lastTick) & 0xffffffff) >= delay then
            local jump = not lastX or (here.x-lastX)^2 + (here.y-lastY)^2 > 50.0^2
            lastX, lastY, lastTick = here.x, here.y, now
            for id, item in pairs(tracked) do
                if jump or not item.farAt or ((now-item.farAt) & 0xffffffff) >= 400 then
                    update(id, item, here, player, now)
                end
            end
        end
        return burst > 0 and 0 or delay
    end

    -- Wenn ein Spiel-Build eine Blip-Abfrage nicht unterstützt, bleibt das HUD bedienbar.
    local function runTick()
        local ok, delay = pcall(tick)
        if ok then return delay end
        failed = true
        setRangeActive(false)
        print('[zyvera_hud] 100-m-Filter deaktiviert. '..tostring(delay))
        return 1000
    end

    setRangeActive = function(enabled)
        if failed and enabled then return end
        enabled = not not enabled
        if enabled == active then return end
        active = enabled
        if active then
            lastCount, lastPoll, lastTick, lastX, lastY = nil, nil, nil, nil, nil
            runTick()
        else
            for id, item in pairs(tracked) do restore(id, item) end
        end
    end

    CreateThread(function()
        while true do
            if active then Wait(runTick()) else Wait(100) end
        end
    end)

    local function onStop(name)
        if name == GetCurrentResourceName() then setRangeActive(false) end
    end
    AddEventHandler('onResourceStop', onStop)
    AddEventHandler('onClientResourceStop', onStop)
end
-- ZY_MINIMAP_RANGE_END

local configured = false
local lastAspect = nil
local lastSafeZone = nil

-- ZYVERA Enhanced Radar Mask
local radarMaskLoaded = false

-- ZY_MAP_RESPONSIVE_1
local lastW,lastH
-- Lokale Zustände für die bestehenden Spawn- und Diagnosefunktionen.
local maskAttempted = false
local maskTest = false
local maskSource = 'Kreis wird geladen'
-- ZY_MAP_FRAMELESS_4
local circle = {
    dict='zyv_mapdisc_v4', name='disc', stream='zyv_hud_ring2',
    target='platform:/textures/graphics', slot='radarmasksm'
}
local function clearCircle()
    if circle.bound then
        pcall(RemoveReplaceTexture,circle.target,circle.slot)
    end
    if circle.requested then
        pcall(SetStreamedTextureDictAsNoLongerNeeded,circle.stream)
    end
    circle.bound,circle.requested,circle.deadline,circle.failed = nil,nil,nil,nil
    radarMaskLoaded,maskAttempted,configured = false,false,false
    maskSource = maskTest and 'GTA (Vergleich)' or 'Kreis wird geladen'
end

local function buildCircle()
    -- Keine Abhängigkeit von einem PNG-Dateipfad. Die zurückgegebene Textur
    -- anhand ihrer Abmessungen prüfen, nicht am Zahlenwert des TXD-Handles.
    if circle.txd == nil then circle.txd = CreateRuntimeTxd(circle.dict) end
    if circle.txd == nil or circle.txd == false then return false end
    if circle.tex == nil then
        local uri = 'data:image/png;base64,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'
        circle.tex = CreateRuntimeTextureFromImage(circle.txd,circle.name,uri)
    end
    if circle.tex ~= nil and circle.tex ~= false then
        local ok,w,h = pcall(function()
            return GetRuntimeTextureWidth(circle.tex),GetRuntimeTextureHeight(circle.tex)
        end)
        if ok and w == 512 and h == 512 then return true end
    end
    local dim = GetTextureResolution(circle.dict,circle.name)
    return dim and dim.x == 512 and dim.y == 512
end

local function applyCircle(dict,name)
    local ok,result = pcall(AddReplaceTexture,circle.target,circle.slot,dict,name)
    if not ok or result == false then
        print('[ZYVERA RADAR V4] Texturwechsel fehlgeschlagen: '..tostring(result))
        return false
    end
    circle.bound,radarMaskLoaded,configured = true,true,false
    maskSource = 'Kreis 512x512 ('..dict..')'
    print('[ZYVERA RADAR V4] '..maskSource..' angefordert')
    return true
end

local function pollCircle()
    if maskTest then return end
    if circle.bound and (not radarMaskLoaded or not maskAttempted) then clearCircle() end
    if circle.bound or circle.failed then return end
    if not maskAttempted or not circle.deadline then
        maskAttempted = true
        local jsOk,jsReady = pcall(function() return exports[GetCurrentResourceName()]:zyvDiscReady4() end)
        if jsOk and jsReady and applyCircle('zyv_mapdisc_js4',circle.name) then return end
        local found,dim = pcall(GetTextureResolution,'zyv_mapdisc_js4',circle.name)
        if found and dim and dim.x == 512 and dim.y == 512 and applyCircle('zyv_mapdisc_js4',circle.name) then return end
        local ok,ready = pcall(buildCircle)
        if ok and ready and applyCircle(circle.dict,circle.name) then return end
        print('[ZYVERA RADAR V4] PNG nicht bereit, prüfe YTD. TXD='..tostring(circle.txd)..' / Textur='..tostring(circle.tex))
        circle.deadline = GetGameTimer()+10000
        circle.requested = true
        RequestStreamedTextureDict(circle.stream,false)
    end
    if HasStreamedTextureDictLoaded(circle.stream) then
        local size = GetTextureResolution(circle.stream,circle.slot)
        if size and size.x == 512 and size.y == 512 then
            if applyCircle(circle.stream,circle.slot) then return end
            circle.failed = true
        end
    end
    if circle.failed or GetGameTimer() >= circle.deadline then
        circle.failed = true
        maskSource = 'GTA (Kreismaske nicht verfügbar)'
        print('[ZYVERA RADAR V4] '..maskSource)
    end
end
local function ensureCircle()
    if circle.failed or maskTest or (circle.bound and radarMaskLoaded and maskAttempted) then return end
    local ok,err = pcall(pollCircle)
    if not ok then
        circle.failed = true
        maskSource = 'GTA (Kreismaske nicht verfügbar)'
        print('[ZYVERA RADAR V4] '..tostring(err):sub(1,140))
    end
end
-- ZY_MAP_FRAMELESS_4_END


-- ZY_HUD_LAYOUT_5
local frame5
local function measure5()
    SetScriptGfxAlign(76,84) -- L/T wie alle drei Radarkomponenten
    if SetScriptGfxAlignParams then SetScriptGfxAlignParams(0.0,0.0,0.0,0.0) end
    local x,y = GetScriptGfxPosition(0.0,0.0)
    local u,v = GetScriptGfxPosition(0.5,0.5)
    return x,y,2*(u-x),2*(v-y)
end

-- Auch nach einem Neuladen der Browseroberfläche das letzte Layout liefern.
RegisterNUICallback('zyHudLayoutReady5',function(_,cb)
    cb({ok=true})
    if frame5 then SendNUIMessage(frame5) end
end)

local function geometry5(w,h,safe)
    local ok,x,y,sx,sy = pcall(measure5)
    ResetScriptGfxAlign()
    local inset = math.max(0.0,math.min(0.05,(1.0-safe)*0.5))
    if not ok or not (sx > 0.01 and sy > 0.01 and sx < 4 and sy < 4) then
        sx,sy = math.min(1.0,16*h/(9*w)),1.0
        x,y = (1-sx)*0.5+inset*sx,inset
    end
    -- Eine gemeinsame Fläche in echten Bildschirmpixeln, auch bei 16:10.
    local d = math.floor(math.min(0.16*h,0.24*w)+0.5)
    local right = math.floor(math.max(inset*w,0.015*w,math.min(0.026*h,0.05*w))+0.5)
    local header = math.floor(math.max(inset,0.02)*h+0.5)
    local top = header+math.floor(0.08*h+0.5)
    local hudRight = right
    if w == 1980 and h == 1200 then right = right + 32 end -- ZY_MAP_1980_X
    frame5 = {action='zyHudLayout5',hudRight=hudRight/w,right=right/w,header=header/h,top=top/h,diameter=d/h}
    SendNUIMessage(frame5)
    return w-right-d,top,d,x,y,sx,sy
end

-- ZY_MAP_CENTER_V2
local mapFineX = {}
local function configureMinimap(w,h,aspect,safe)
    local left,top,d,x0,y0,sx,sy = geometry5(w,h,safe)
    local function place(name,l,t,width,height)
        if h == 1200 and (w == 1980 or w == 1920) then
            local px,py,pw,ph = l,t,width,height
            -- Die Kartenmitte liegt im Referenzbild 122 von 127 Kartenpixeln zu weit links.
            -- Für Karte, Maske und den breiteren Schatten gilt derselbe Mittelpunktversatz.
            local correction = d * (122.0 / 127.0) + (mapFineX[w] or 0)
            local dx = (px + pw - w + correction) / w + x0
            SetMinimapComponentPosition(name,'R','T',
                dx/sx,(py/h-y0)/sy,pw/(w*sx),ph/(h*sy))
            return
        end
        SetMinimapComponentPosition(name,'L','T',
            (l/w-x0)/sx,(t/h-y0)/sy,width/(w*sx),height/(h*sy))
    end
    SetMinimapClipType(1)
    place('minimap',left,top,d,d)
    -- ZY_MAP_NATIVE_3
    local bw,bh = d/0.530,d/0.670
    place('minimap_mask',left,top,d,d)
    if circle.bound then
        place('minimap_blur',left,top,d,d)
    else
        place('minimap_blur',left-0.112*bw,top-0.165*bh,bw,bh)
    end
    SetRadarBigmapEnabled(true,false)
    Wait(0)
    SetRadarBigmapEnabled(false,false)
    lastW,lastH,lastAspect,lastSafeZone = w,h,aspect,safe
    configured = true
end

local function updateMapLayout()
    local w,h = GetActiveScreenResolution()
    if not w or not h or w <= 0 or h <= 0 then return end
    local aspect,safe = GetAspectRatio(false),GetSafeZoneSize()
    ensureCircle()
    if not configured or lastW ~= w or lastH ~= h or lastAspect ~= aspect or lastSafeZone ~= safe then
        configureMinimap(w,h,aspect,safe)
    end
end

local zvRadarHud,zvDispatch
local function readFlags()
    local state=LocalPlayer.state
    zvRadarHud=state.zyveraHudVisible==true
    zvDispatch=state['zyvera_md:dispatchRadar']==true
end
local function onFlag(bag,key,value)
    if bag~='player:'..GetPlayerServerId(PlayerId()) then return end
    if key=='zyveraHudVisible' then zvRadarHud=value==true else zvDispatch=value==true end
end
AddStateBagChangeHandler('zyveraHudVisible',nil,onFlag)
AddStateBagChangeHandler('zyvera_md:dispatchRadar',nil,onFlag)
CreateThread(function()
    while true do readFlags() Wait(2500) end
end)

CreateThread(function()
    while true do
        local visible = zvRadarHud

        local showRadar =
            Config.Minimap.enabled
            and visible and not zvDispatch
            and (not Config.Minimap.vehicleOnly or GetVehiclePedIsIn(PlayerPedId(), false) ~= 0)
            and not IsPauseMenuActive()

        -- ZY_MAP_ON_FOOT_1
        setRangeActive(showRadar and not zvDispatch)
        ZyveraHudMapPanel(showRadar and not zvDispatch)

        if zvDispatch then
            if circle.bound or circle.requested then clearCircle() end
            configured = false
        elseif showRadar then
            updateMapLayout()

            DisplayRadar(true)
        else
            if not IsRadarHidden() then DisplayRadar(false) end
        end

        Wait(200)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then
        return
    end


    clearCircle()
    SetMinimapClipType(0)
    DisplayRadar(false)
end)

-- ZYVERA Native Radar Health Bars

CreateThread(function()
    local minimap = RequestScaleformMovie('minimap')

    local timeout = GetGameTimer() + 10000

    while not HasScaleformMovieLoaded(minimap) do
        if GetGameTimer() > timeout then
            print('[ZYVERA HUD] Minimap Scaleform nicht verfuegbar')
            return
        end

        Wait(100)
    end

    while true do
        if zvRadarHud
            and Config.Minimap.enabled
            and (not Config.Minimap.vehicleOnly or IsPedInAnyVehicle(PlayerPedId(), false) or zvDispatch)
            and not IsPauseMenuActive() then

            BeginScaleformMovieMethod(
                minimap,
                'SETUP_HEALTH_ARMOUR'
            )

            ScaleformMovieMethodAddParamInt(3)
            EndScaleformMovieMethod()

            Wait(0)
        else
            Wait(250)
        end
    end
end)


-- ZYVERA Minimap Diagnose
RegisterCommand('zyveraminimap', function(_, args)
    local mode = args[1]
    if mode == 'x' then
        local w,h = GetActiveScreenResolution()
        if h ~= 1200 or (w ~= 1980 and w ~= 1920) then
            print('[ZYVERA] Korrektur nur bei 1920 oder 1980 x 1200 aktiv.')
            return
        end
        local n = tonumber(args[2])
        if n and n >= -250 and n <= 250 and n == math.floor(n) then
            mapFineX[w] = n
            configured = false
        end
        print(('[ZYVERA] %dx%d | Feinversatz %d | zyveraminimap x -5 links, 5 rechts, 0 Standard'):format(
            w,h,mapFineX[w] or 0))
        return
    end

    if mode == 'test' then
        maskTest = not maskTest
        configured = false
        clearCircle()
        print('[ZYVERA RADAR] ' .. maskSource .. ' | zyveraminimap test zum Umschalten')
        return
    end

    if mode == 'status' then
        if frame5 and lastW and lastH then
            print(('[ZYVERA HUD V5] %dx%d | rechts %.0f | oben %.0f | Durchmesser %.0f px'):format(
                lastW,lastH,frame5.right*lastW,frame5.top*lastH,frame5.diameter*lastH))
        end
        print(('[ZYVERA RADAR] %sx%s | Safezone %s | Maske %s'):format(
            tostring(lastW),tostring(lastH),tostring(lastSafeZone),maskSource))
        print('[ZYVERA RADAR] HUD: ' ..
            tostring(LocalPlayer.state.zyveraHudVisible))

        print('[ZYVERA RADAR] Gameplay Kamera: ' ..
            tostring(IsGameplayCamRendering()))

        print('[ZYVERA RADAR] Radar versteckt: ' ..
            tostring(IsRadarHidden()))

        print('[ZYVERA RADAR] Fahrzeug: ' ..
            tostring(GetVehiclePedIsIn(PlayerPedId(), false)))

        return
    end

    if mode == 'refresh' then
        maskTest = false
        clearCircle()
        configured = false
        print('[ZYVERA RADAR] Neuinitialisierung angefordert')
        return
    end

    print('Benutzung: zyveraminimap status | refresh')
end, false)

-- ZYVERA Resmon Paket 2.0

-- ZYVERA Resmon Paket 4.0

-- ZYVERA Resmon Paket 8.0


-- ZYVERA_RELOG_MINIMAP_V2

local function invalidateMinimap()
    configured = false
    lastAspect = nil
    lastSafeZone = nil
    if not radarMaskLoaded then
        maskAttempted = false
    end
end

AddEventHandler('zyvera:client:spawnCompleted', function()
    invalidateMinimap()
    readFlags()
    print('[ZYVERA HUD] Minimap nach Spawn neu kalibrieren')
end)

AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    invalidateMinimap()
end)

AddEventHandler('QBCore:Client:OnPlayerUnload', function()
    invalidateMinimap()
    zvRadarHud = false
end)

-- ZYVERA_RADAR_STYLE_V3 • Liefert nur den Filterzustand. Die Geometrie bleibt beim vorhandenen HUD.
do
    local enabled, last = false, nil
    local function notify(force)
        local sw, sh = GetActiveScreenResolution()
        local hide = IsRadarHidden() or IsPauseMenuActive()
            or (type(IsBigmapActive) == 'function' and IsBigmapActive())
            or (type(IsBigmapFull) == 'function' and IsBigmapFull())
        local key = table.concat({sw, sh, tostring(hide), tostring(enabled)}, '/')
        if force or last ~= key then
            last = key
            SendNUIMessage({
                action='zyveraRadarFilter', enabled=enabled,
                hidden=hide, sw=sw, sh=sh
            })
        end
    end
    RegisterCommand('zymap', function(_, args)
        local cmd = (args[1] or 'status'):lower()
        if cmd == 'klar' then
            enabled = true
        elseif cmd == 'aus' or cmd == 'reset' then
            enabled = false
        elseif cmd ~= 'status' then
            print('[ZYVERA] zymap klar | aus | status')
            return
        end
        notify(true)
        print('[ZYVERA] Kartenfilter ' .. (enabled and 'angefordert' or 'aus') .. ' • Originalgröße')
    end,false)
    CreateThread(function()
        while true do
            if enabled then notify(false) end
            Wait(enabled and 200 or 1000)
        end
    end)
end
