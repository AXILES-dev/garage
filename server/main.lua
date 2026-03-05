local ESX = exports['es_extended']:getSharedObject()
local resName = GetCurrentResourceName()

local function trimPlate(plate)
    if not plate then return nil end
    return (plate:gsub('%s+', '')):upper()
end

local function isBoss(xPlayer)
    return xPlayer and xPlayer.job and xPlayer.job.grade_name == Config.BossGradeName
end

local function decodeProps(v)
    if not v then return nil end
    if type(v) == "table" then return v end
    local ok, data = pcall(json.decode, v)
    if ok then return data end
    return nil
end

local function statusLabel(stored)
    stored = tonumber(stored) or 0
    if stored == 1 then return "Rangé" end
    if stored == 2 then return "Fourrière" end
    return "Sorti"
end

local function merge(a, b)
    local out = {}
    for _, v in ipairs(a or {}) do out[#out+1] = v end
    for _, v in ipairs(b or {}) do out[#out+1] = v end
    return out
end

-- =========================
-- LISTES PERSONNEL
-- =========================
lib.callback.register(resName..':getPersonalVehicles', function(source, vType)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return {} end
    vType = vType or 'car'

    local o = MySQL.query.await(([[
        SELECT 'owned' as src,
               %s as plate,
               %s as vehicle,
               %s as stored,
               %s as garage,
               %s as type,
               %s as job,
               %s as society
        FROM %s
        WHERE %s = ? AND (%s IS NULL OR %s = '')
          AND %s = ?
    ]]):format(
        Config.Columns.owned_plate,
        Config.Columns.owned_vehicle,
        Config.Columns.owned_stored,
        Config.Columns.owned_garage,
        Config.Columns.owned_type,
        Config.Columns.owned_job,
        Config.Columns.owned_society,
        Config.Tables.owned,
        Config.Columns.owned_owner,
        Config.Columns.owned_society, Config.Columns.owned_society,
        Config.Columns.owned_type
    ), { xPlayer.identifier, vType }) or {}

    local b = MySQL.query.await(([[
        SELECT 'boutique' as src,
               %s as plate,
               %s as vehicle,
               %s as stored,
               %s as garage,
               %s as type,
               NULL as job,
               %s as society
        FROM %s
        WHERE %s = ? AND (%s IS NULL OR %s = '')
          AND %s = ?
    ]]):format(
        Config.Columns.bout_plate,
        Config.Columns.bout_vehicle,
        Config.Columns.bout_stored,
        Config.Columns.bout_garage,
        Config.Columns.bout_type,
        Config.Columns.bout_society,
        Config.Tables.boutique,
        Config.Columns.bout_identifier,
        Config.Columns.bout_society, Config.Columns.bout_society,
        Config.Columns.bout_type
    ), { xPlayer.identifier, vType }) or {}

    -- add status label
    for _, v in ipairs(o) do v.status = statusLabel(v.stored) end
    for _, v in ipairs(b) do v.status = statusLabel(v.stored) end

    return merge(o, b)
end)

-- =========================
-- LISTES SOCIETE
-- =========================
lib.callback.register(resName..':getSocietyVehicles', function(source, vType)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or not xPlayer.job then return {} end
    vType = vType or 'car'
    local jobName = xPlayer.job.name

    local o = MySQL.query.await(([[
        SELECT 'owned' as src,
               %s as plate,
               %s as vehicle,
               %s as stored,
               %s as garage,
               %s as type,
               %s as job,
               %s as society
        FROM %s
        WHERE (%s = ? OR %s = ?)
          AND %s = ?
    ]]):format(
        Config.Columns.owned_plate,
        Config.Columns.owned_vehicle,
        Config.Columns.owned_stored,
        Config.Columns.owned_garage,
        Config.Columns.owned_type,
        Config.Columns.owned_job,
        Config.Columns.owned_society,
        Config.Tables.owned,
        Config.Columns.owned_job, Config.Columns.owned_society,
        Config.Columns.owned_type
    ), { jobName, jobName, vType }) or {}

    local b = MySQL.query.await(([[
        SELECT 'boutique' as src,
               %s as plate,
               %s as vehicle,
               %s as stored,
               %s as garage,
               %s as type,
               NULL as job,
               %s as society
        FROM %s
        WHERE %s = ?
          AND %s = ?
    ]]):format(
        Config.Columns.bout_plate,
        Config.Columns.bout_vehicle,
        Config.Columns.bout_stored,
        Config.Columns.bout_garage,
        Config.Columns.bout_type,
        Config.Columns.bout_society,
        Config.Tables.boutique,
        Config.Columns.bout_society,
        Config.Columns.bout_type
    ), { jobName, vType }) or {}

    for _, v in ipairs(o) do v.status = statusLabel(v.stored) end
    for _, v in ipairs(b) do v.status = statusLabel(v.stored) end

    return merge(o, b)
end)

-- =========================
-- LISTE FOURRIERE (perso + soc)
-- =========================
lib.callback.register(resName..':getImpoundList', function(source, vType)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or not xPlayer.job then return {} end
    vType = vType or 'car'
    local jobName = xPlayer.job.name

    local out = {}

    -- perso owned
    local po = MySQL.query.await(([[
        SELECT 'owned' as src, %s as plate, %s as vehicle, %s as stored, %s as type, 0 as isSociety
        FROM %s
        WHERE %s = ? AND (%s IS NULL OR %s = '') AND %s = ? AND %s = 2
    ]]):format(
        Config.Columns.owned_plate, Config.Columns.owned_vehicle, Config.Columns.owned_stored, Config.Columns.owned_type,
        Config.Tables.owned,
        Config.Columns.owned_owner,
        Config.Columns.owned_society, Config.Columns.owned_society,
        Config.Columns.owned_type, Config.Columns.owned_stored
    ), { xPlayer.identifier, vType }) or {}

    -- perso boutique
    local pb = MySQL.query.await(([[
        SELECT 'boutique' as src, %s as plate, %s as vehicle, %s as stored, %s as type, 0 as isSociety
        FROM %s
        WHERE %s = ? AND (%s IS NULL OR %s = '') AND %s = ? AND %s = 2
    ]]):format(
        Config.Columns.bout_plate, Config.Columns.bout_vehicle, Config.Columns.bout_stored, Config.Columns.bout_type,
        Config.Tables.boutique,
        Config.Columns.bout_identifier,
        Config.Columns.bout_society, Config.Columns.bout_society,
        Config.Columns.bout_type, Config.Columns.bout_stored
    ), { xPlayer.identifier, vType }) or {}

    -- soc owned
    local so = MySQL.query.await(([[
        SELECT 'owned' as src, %s as plate, %s as vehicle, %s as stored, %s as type, 1 as isSociety
        FROM %s
        WHERE (%s = ? OR %s = ?) AND %s = ? AND %s = 2
    ]]):format(
        Config.Columns.owned_plate, Config.Columns.owned_vehicle, Config.Columns.owned_stored, Config.Columns.owned_type,
        Config.Tables.owned,
        Config.Columns.owned_job, Config.Columns.owned_society,
        Config.Columns.owned_type, Config.Columns.owned_stored
    ), { jobName, jobName, vType }) or {}

    -- soc boutique
    local sb = MySQL.query.await(([[
        SELECT 'boutique' as src, %s as plate, %s as vehicle, %s as stored, %s as type, 1 as isSociety
        FROM %s
        WHERE %s = ? AND %s = ? AND %s = 2
    ]]):format(
        Config.Columns.bout_plate, Config.Columns.bout_vehicle, Config.Columns.bout_stored, Config.Columns.bout_type,
        Config.Tables.boutique,
        Config.Columns.bout_society, Config.Columns.bout_type, Config.Columns.bout_stored
    ), { jobName, vType }) or {}

    out = merge(out, po)
    out = merge(out, pb)
    out = merge(out, so)
    out = merge(out, sb)

    for _, v in ipairs(out) do v.status = "Fourrière" end
    return out
end)

-- =========================
-- ASSIGN SOCIETY (boss)
-- =========================
lib.callback.register(resName..':assignToSociety', function(source, plate)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer or not xPlayer.job then return { ok=false, msg="player" } end
    if not isBoss(xPlayer) then return { ok=false, msg="not_boss" } end

    plate = trimPlate(plate)
    local jobName = xPlayer.job.name

    -- owned (only if owner = player)
    local changed = MySQL.update.await(
        ("UPDATE %s SET %s = ?, %s = ? WHERE %s = ? AND %s = ?")
            :format(Config.Tables.owned, Config.Columns.owned_society, Config.Columns.owned_job, Config.Columns.owned_plate, Config.Columns.owned_owner),
        { jobName, jobName, plate, xPlayer.identifier }
    )
    if changed and changed > 0 then
        return { ok=true }
    end

    -- boutique (only if identifier = player)
    changed = MySQL.update.await(
        ("UPDATE %s SET %s = ? WHERE %s = ? AND %s = ?")
            :format(Config.Tables.boutique, Config.Columns.bout_society, Config.Columns.bout_plate, Config.Columns.bout_identifier),
        { jobName, plate, xPlayer.identifier }
    )
    if changed and changed > 0 then
        return { ok=true }
    end

    return { ok=false, msg="not_found_or_not_owner" }
end)

-- =========================
-- TAKE OUT (stored must be 1)
-- =========================
local function setStored(src, plate, stored, garageId, props)
    if src == "owned" then
        return MySQL.update.await(
            ("UPDATE %s SET %s = ?, %s = ?, %s = ?, %s = ? WHERE %s = ?")
                :format(
                    Config.Tables.owned,
                    Config.Columns.owned_stored,
                    Config.Columns.owned_impounded,
                    Config.Columns.owned_garage,
                    Config.Columns.owned_vehicle,
                    Config.Columns.owned_plate
                ),
            { stored, (stored == 2) and 1 or 0, garageId, props and json.encode(props) or nil, plate }
        )
    else
        return MySQL.update.await(
            ("UPDATE %s SET %s = ?, %s = ?, %s = ? WHERE %s = ?")
                :format(
                    Config.Tables.boutique,
                    Config.Columns.bout_stored,
                    Config.Columns.bout_garage,
                    Config.Columns.bout_vehicle,
                    Config.Columns.bout_plate
                ),
            { stored, garageId, props and json.encode(props) or nil, plate }
        )
    end
end

lib.callback.register(resName..':takeOut', function(source, plate, garageId)
    plate = trimPlate(plate)
    if not plate then return { ok=false, msg="plate" } end

    local row = MySQL.single.await(
        ("SELECT 'owned' as src, %s as vehicle, %s as stored FROM %s WHERE %s = ? LIMIT 1")
            :format(Config.Columns.owned_vehicle, Config.Columns.owned_stored, Config.Tables.owned, Config.Columns.owned_plate),
        { plate }
    )
    if not row then
        row = MySQL.single.await(
            ("SELECT 'boutique' as src, %s as vehicle, %s as stored FROM %s WHERE %s = ? LIMIT 1")
                :format(Config.Columns.bout_vehicle, Config.Columns.bout_stored, Config.Tables.boutique, Config.Columns.bout_plate),
            { plate }
        )
    end
    if not row then return { ok=false, msg="not_found" } end

    local stored = tonumber(row.stored) or 0
    if stored == 0 then return { ok=false, msg="already_out" } end
    if stored == 2 then return { ok=false, msg="impounded" } end

    local props = decodeProps(row.vehicle)
    local changed = setStored(row.src, plate, 0, garageId, nil)
    if not changed or changed <= 0 then return { ok=false, msg="sql" } end

    return { ok=true, props=props }
end)

-- =========================
-- STORE (stored=1)
-- =========================
lib.callback.register(resName..':store', function(source, plate, garageId, props)
    plate = trimPlate(plate)
    if not plate then return { ok=false } end

    local existsOwned = MySQL.scalar.await(
        ("SELECT 1 FROM %s WHERE %s = ? LIMIT 1"):format(Config.Tables.owned, Config.Columns.owned_plate),
        { plate }
    )
    local src = existsOwned and "owned" or "boutique"

    local changed = setStored(src, plate, 1, garageId, props)
    return { ok = changed and changed > 0 }
end)

-- =========================
-- IMPOUND (stored=2)
-- =========================
lib.callback.register(resName..':impound', function(source, plate)
    plate = trimPlate(plate)
    if not plate then return { ok=false } end

    local existsOwned = MySQL.scalar.await(
        ("SELECT 1 FROM %s WHERE %s = ? LIMIT 1"):format(Config.Tables.owned, Config.Columns.owned_plate),
        { plate }
    )
    local src = existsOwned and "owned" or "boutique"
    local changed = setStored(src, plate, 2, nil, nil)
    return { ok = changed and changed > 0 }
end)

-- =========================
-- TAKE OUT IMPOUND (pay + stored=0)
-- =========================
lib.callback.register(resName..':takeOutImpound', function(source, plate)
    local xPlayer = ESX.GetPlayerFromId(source)
    if not xPlayer then return { ok=false, msg="player" } end

    plate = trimPlate(plate)
    if not plate then return { ok=false, msg="plate" } end

    if Config.ImpoundFee > 0 then
        if xPlayer.getMoney() < Config.ImpoundFee then
            return { ok=false, msg="not_enough_money" }
        end
        xPlayer.removeMoney(Config.ImpoundFee)
    end

    local row = MySQL.single.await(
        ("SELECT 'owned' as src, %s as vehicle FROM %s WHERE %s = ? AND %s = 2 LIMIT 1")
            :format(Config.Columns.owned_vehicle, Config.Tables.owned, Config.Columns.owned_plate, Config.Columns.owned_stored),
        { plate }
    )
    if not row then
        row = MySQL.single.await(
            ("SELECT 'boutique' as src, %s as vehicle FROM %s WHERE %s = ? AND %s = 2 LIMIT 1")
                :format(Config.Columns.bout_vehicle, Config.Tables.boutique, Config.Columns.bout_plate, Config.Columns.bout_stored),
            { plate }
        )
    end
    if not row then return { ok=false, msg="not_found" } end

    local props = decodeProps(row.vehicle)
    local changed = setStored(row.src, plate, 0, nil, nil)
    if not changed or changed <= 0 then return { ok=false, msg="sql" } end

    -- detect if society (for keys UI)
    local isSociety = false
    if row.src == "owned" then
        local soc = MySQL.scalar.await(("SELECT %s FROM %s WHERE %s = ? LIMIT 1")
            :format(Config.Columns.owned_society, Config.Tables.owned, Config.Columns.owned_plate), { plate })
        isSociety = soc and soc ~= ''
    else
        local soc = MySQL.scalar.await(("SELECT %s FROM %s WHERE %s = ? LIMIT 1")
            :format(Config.Columns.bout_society, Config.Tables.boutique, Config.Columns.bout_plate), { plate })
        isSociety = soc and soc ~= ''
    end

    return { ok=true, props=props, isSociety=isSociety }
end)

-- =========================
-- SHARE KEYS TO SOCIETY
-- =========================
RegisterNetEvent(resName..":shareSocietyKeys", function(plate, jobName)
    if not Config.Carlock.enabled then return end
    plate = trimPlate(plate)
    if not plate or not jobName then return end

    for _, pid in ipairs(ESX.GetPlayers()) do
        local xp = ESX.GetPlayerFromId(pid)
        if xp and xp.job and xp.job.name == jobName then
            Config.Carlock.shareKey(pid, plate)
        end
    end
end)

-- =========================
-- /dv => impound + delete
-- (désactive ton ancien /dv si conflit)
-- =========================
if Config.EnableDVImpoundCommand then
    RegisterCommand(Config.DVCommand, function(source)
        TriggerClientEvent(resName..":dvClient", source)
    end, false)
end

-- ===========
-- /impoundplate <PLAQUE>
-- Met un véhicule en fourrière via la plaque (stored=2)
-- Commande discrète + permission ACE
-- ===========

local function hasImpoundPerm(source)
    -- permission ACE : add_ace group.admin axiles.impoundplate allow
    -- ou add_principal identifier.license:xxxx group.admin
    return IsPlayerAceAllowed(source, "axiles.impoundplate")
end

RegisterCommand("impoundplate", function(source, args)
    if source == 0 then
        print("^1[AXILES_GARAGE]^7 Cette commande doit être exécutée en jeu (source player).")
        return
    end

    if not hasImpoundPerm(source) then
        TriggerClientEvent('ox_lib:notify', source, { title="Garage", description="Accès refusé.", type="error" })
        return
    end

    local plate = args[1]
    if not plate or plate == "" then
        TriggerClientEvent('ox_lib:notify', source, { title="Garage", description="Usage: /impoundplate PLAQUE", type="error" })
        return
    end

    plate = (plate:gsub('%s+', '')):upper()

    -- On essaye owned_vehicles
    local ownedExists = MySQL.scalar.await(
        ("SELECT 1 FROM %s WHERE %s = ? LIMIT 1"):format(Config.Tables.owned, Config.Columns.owned_plate),
        { plate }
    )

    local ok = false
    if ownedExists then
        local changed = MySQL.update.await(
            ("UPDATE %s SET %s = 2, %s = 1 WHERE %s = ?")
                :format(Config.Tables.owned, Config.Columns.owned_stored, Config.Columns.owned_impounded, Config.Columns.owned_plate),
            { plate }
        )
        ok = changed and changed > 0
    else
        -- Sinon boutique_vehicles
        local boutExists = MySQL.scalar.await(
            ("SELECT 1 FROM %s WHERE %s = ? LIMIT 1"):format(Config.Tables.boutique, Config.Columns.bout_plate),
            { plate }
        )
        if boutExists then
            local changed = MySQL.update.await(
                ("UPDATE %s SET %s = 2 WHERE %s = ?")
                    :format(Config.Tables.boutique, Config.Columns.bout_stored, Config.Columns.bout_plate),
                { plate }
            )
            ok = changed and changed > 0
        end
    end

    if ok then
        TriggerClientEvent('ox_lib:notify', source, { title="Garage", description=("Véhicule %s mis en fourrière."):format(plate), type="success" })
    else
        TriggerClientEvent('ox_lib:notify', source, { title="Garage", description=("Aucun véhicule trouvé pour %s."):format(plate), type="error" })
    end
end, false)