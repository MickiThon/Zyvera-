Config = {}

Config.ServerName = 'ZYVERA'
Config.ServerSubtitle = 'ROLEPLAY ENHANCED'

Config.UpdateInterval = 200
Config.VehicleUpdateInterval = 100

Config.ShowCash = false
Config.ShowHealth = true
Config.ShowArmor = true
Config.ShowHunger = true
Config.ShowThirst = true
Config.ShowVoice = true

Config.ArmorAnimation = 900
Config.HealthAnimation = 500
Config.DamageFlash = true

Config.Minimap = {
    enabled = true,
    vehicleOnly = false,
    position = 'top-right',
    shape = 'circle'
}

Config.Vehicle = {
    enabled = true,
    speedUnit = 'kmh',
    showRPM = true,
    showFuel = true,
    showGear = true,
    showLock = true,
    showEngine = true,
    showSeatbelt = true,
    showLights = true,
    showEmergencyLights = true
}

-- Ergänzungen für Einsatzfahrzeuge außerhalb der Fahrzeugklasse 18.
Config.EmergencyModels = {
    'policeb', 'policeb2', 'predator', 'polignus', 'polbuffalo', 'polbuffalo6'
}

-- Fahrzeugradar für PD und Sheriff. Modellnamen für weitere Streifenwagen ergänzen.
Config.Radar = {
    enabled = true,
    key = 'R',
    interval = 200, -- Millisekunden
    range = 100, -- Meter
    models = {
        'police', 'police2', 'police3', 'police4', 'police5', 'police6',
        'sheriff', 'sheriff2', 'policeb', 'policeb2', 'policet', 'policet3',
        'polgauntlet', 'polcaracara', 'polcoquette4', 'poldominator10',
        'poldorado', 'polfaction2', 'polgreenwood', 'polimpaler5', 'polimpaler6',
        'polterminus', 'policeold1', 'policeold2', 'riot', 'riot2',
        'polignus', 'polbuffalo', 'polbuffalo6'
    }
}

Config.Colors = {
    blue = '#397bff',
    purple = '#a345ef',
    red = '#fa397a',
    health = '#ba3657',
    armor = '#639fff',
    hunger = '#e9b86a',
    thirst = '#61c9f4',
    voice = '#b47afb',
    active = '#70dca6',
    warning = '#ff626d'
}

Config.HideDuringCharacterMenu = true
Config.HideDuringPauseMenu = true
