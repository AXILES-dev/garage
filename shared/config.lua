Config = Config or {}

Config.BossGradeName = 'boss'

Config.EnableDVImpoundCommand = true
Config.DVCommand = 'dv'

Config.ImpoundFee = 2500 -- sortie fourrière

Config.Tables = {
    owned = "owned_vehicles",
    boutique = "boutique_vehicles",
}

-- ⚠️ Owned a bien "job" (pas jobName)
Config.Columns = {
    -- owned_vehicles
    owned_owner = "owner",
    owned_plate = "plate",
    owned_vehicle = "vehicle",
    owned_type = "type",
    owned_stored = "stored",
    owned_garage = "garage",
    owned_job = "job",
    owned_society = "society",
    owned_impounded = "impounded",

    -- boutique_vehicles
    bout_identifier = "identifier",
    bout_plate = "plate",
    bout_vehicle = "vehicle",
    bout_type = "type",
    bout_stored = "stored",
    bout_garage = "garage",
    bout_society = "society",
}

-- WX CARLOCK
Config.Carlock = {
    enabled = true,
    shareKey = function(playerId, plate)
        exports["wx_carlock"]:shareKey(playerId, plate)
    end
}

Config.DefaultPedModel = `s_m_m_security_01`

-- =========================
-- GARAGES (par type)
-- id = clef duplicable
-- =========================
Config.Garages = {
    -- Exemple (remplace/ajoute tes coords)
    pillbox = {
        enabled = true,
        label = 'Garage Véhicules',
        type = 'car', -- car/boat/air
        ped = { coords = vec4(214.6553, -806.9203, 30.8020, 344.0), model = `s_m_m_security_01` },
        blip = { enabled = true, sprite = 357, scale = 0.8, coords = vec3(215.22, -810.18, 30.73), name = "Garage" },
        spawnPoints = {
            vec4(229.45, -800.12, 30.57, 157.0),
            vec4(233.10, -796.20, 30.55, 157.0)
        },
        store = { coords = vec3(215.7999, -787.5425, 30.8286), radius = 4.0 }
    },
}

-- =========================
-- FOURRIERES (points séparés)
-- =========================
Config.Impounds = {
    imp_ls_car = {
        enabled = true,
        label = 'Fourrière (Voitures)',
        type = 'car',
        ped = { coords = vec4(409.20, -1623.80, 29.29, 230.0), model = `s_m_m_dockwork_01` },
        blip = { enabled = true, sprite = 524, scale = 0.8, coords = vec3(409.20, -1623.80, 29.29), name = "Fourrière" },
        spawnPoints = {
            vec4(402.60, -1631.10, 29.29, 230.0)
        }
    },
}