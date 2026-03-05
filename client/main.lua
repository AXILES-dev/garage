local ESX = exports["es_extended"]:getSharedObject()
local resName = GetCurrentResourceName()

local function notify(msg, t)
    lib.notify({ title = "Garage", description = msg, type = t or "info" })
end

local function trimPlate(plate)
    if not plate then return nil end
    return (plate:gsub('%s+', '')):upper()
end

local function getFreeSpawn(spawnPoints)
    for _, sp in ipairs(spawnPoints or {}) do
        local p = vector3(sp.x, sp.y, sp.z)
        if not IsAnyVehicleNearPoint(p.x, p.y, p.z, 2.5) then
            return sp
        end
    end
    return spawnPoints and spawnPoints[1] or nil
end

local function decodeProps(v)
    if not v then return nil end
    if type(v) == "table" then return v end
    local ok, data = pcall(json.decode, v)
    if ok then return data end
    return nil
end

local function getVehicleLabel(vehicle)
    local props = decodeProps(vehicle)
    if not props or not props.model then
        return "Véhicule"
    end

    local model = props.model
    if type(model) == "number" then
        local name = GetDisplayNameFromVehicleModel(model)
        local label = GetLabelText(name)
        return label ~= "NULL" and label or name
    elseif type(model) == "string" then
        local name = GetDisplayNameFromVehicleModel(joaat(model))
        local label = GetLabelText(name)
        return label ~= "NULL" and label or name
    end

    return "Véhicule"
end

local function spawnVehicle(props, spawn)
    if not props or not props.model then
        notify("Props invalides", "error")
        return nil
    end

    local model = props.model
    if type(model) == "string" then model = joaat(model) end
    lib.requestModel(model)

    local veh = CreateVehicle(model, spawn.x, spawn.y, spawn.z, spawn.w or 0.0, true, false)
    SetEntityAsMissionEntity(veh, true, true)
    ESX.Game.SetVehicleProperties(veh, props)
    SetVehicleEngineOn(veh, true, true, false)
    TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)
    return veh
end

-- ==============
-- Actions véhicule
-- ==============
local function openVehicleActions(garageId, garage, v, listType)
    local plate = v.plate

    local options = {
        {
            title = "Sortir",
            icon = "car",
            onSelect = function()
                lib.callback(resName..':takeOut', false, function(res)
                    if not res or not res.ok then
                        notify("Impossible: "..tostring(res and res.msg), "error")
                        return
                    end

                    local sp = getFreeSpawn(garage.spawnPoints)
                    if not sp then notify("Spawn occupé", "error") return end

                    local veh = spawnVehicle(res.props, sp)
                    if veh then
                        notify("Véhicule sorti", "success")
                        if listType == "society" then
                            TriggerServerEvent(resName..":shareSocietyKeys", res.props.plate, ESX.GetPlayerData().job.name)
                        end
                    end
                end, plate, garageId)
            end
        }
    }

    if listType == "personal" then
        options[#options+1] = {
            title = "Attribuer à la société",
            description = "Boss uniquement",
            icon = "building",
            onSelect = function()
                lib.callback(resName..':assignToSociety', false, function(res)
                    if res and res.ok then
                        notify("Attribué à la société", "success")
                    else
                        notify("Impossible: "..tostring(res and res.msg), "error")
                    end
                end, plate)
            end
        }
    end

    lib.registerContext({
        id = resName..'_veh_actions',
        title = ("%s (%s)"):format(plate, v.status or ""),
        options = options
    })
    lib.showContext(resName..'_veh_actions')
end

local function openGarageMenu(garageId, garage)
    local menu = {
        { title = "Véhicules personnels", icon = "user", onSelect = function()
            lib.callback(resName..':getPersonalVehicles', false, function(list)
                local opts = {}
                for _, v in ipairs(list or {}) do
                local vehName = getVehicleLabel(v.vehicle)

                opts[#opts+1] = {
                    title = vehName,
                    description = ("Plaque: %s | Statut: %s"):format(v.plate, v.status or "?"),
                    icon = "car",
                    disabled = (tonumber(v.stored) == 2),
                    onSelect = function()
                        openVehicleActions(garageId, garage, v, "personal")
                    end
                }
            end
                if #opts == 0 then opts[1] = { title = "Rien à afficher", disabled = true } end
                lib.registerContext({ id = resName..'_personal', title = garage.label.." - Perso", options = opts })
                lib.showContext(resName..'_personal')
            end, garage.type)
        end},
        { title = "Véhicules société", icon = "building", onSelect = function()
            lib.callback(resName..':getSocietyVehicles', false, function(list)
                local opts = {}
                for _, v in ipairs(list or {}) do
                local vehName = getVehicleLabel(v.vehicle)

                opts[#opts+1] = {
                    title = vehName,
                    description = ("Plaque: %s | Statut: %s"):format(v.plate, v.status or "?"),
                    icon = "car",
                    disabled = (tonumber(v.stored) == 2),
                    onSelect = function()
                        openVehicleActions(garageId, garage, v, "personal")
                    end
                }
            end
                if #opts == 0 then opts[1] = { title = "Rien à afficher", disabled = true } end
                lib.registerContext({ id = resName..'_society', title = garage.label.." - Société", options = opts })
                lib.showContext(resName..'_society')
            end, garage.type)
        end}
    }

    lib.registerContext({ id = resName..'_garage_root', title = garage.label, options = menu })
    lib.showContext(resName..'_garage_root')
end

local function openImpoundMenu(impoundId, imp)
    lib.callback(resName..':getImpoundList', false, function(list)
        local opts = {}
        for _, v in ipairs(list or {}) do
            local vehName = getVehicleLabel(v.vehicle)
            opts[#opts+1] = {
                title = vehName,
                description = ("Statut: Fourrière | Sortie: %s$"):format(Config.ImpoundFee),
                icon = "truck-tow",
                onSelect = function()
                    lib.callback(resName..':takeOutImpound', false, function(res)
                        if not res or not res.ok then
                            notify("Impossible: "..tostring(res and res.msg), "error")
                            return
                        end

                        local sp = getFreeSpawn(imp.spawnPoints)
                        if not sp then notify("Spawn occupé", "error") return end

                        local veh = spawnVehicle(res.props, sp)
                        if veh then
                            notify("Véhicule sorti de fourrière", "success")
                            if res.isSociety then
                                TriggerServerEvent(resName..":shareSocietyKeys", res.props.plate, ESX.GetPlayerData().job.name)
                            end
                        end
                    end, v.plate)
                end
            }
        end
        if #opts == 0 then opts[1] = { title = "Aucun véhicule en fourrière", disabled = true } end
        lib.registerContext({ id = resName..'_imp_root', title = imp.label, options = opts })
        lib.showContext(resName..'_imp_root')
    end, imp.type)
end

-- ==============
-- /dv => impound + delete
-- ==============
RegisterNetEvent(resName..":dvClient", function()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then
        notify("Tu dois être dans un véhicule", "error")
        return
    end

    local plate = trimPlate(GetVehicleNumberPlateText(veh))
    if not plate then return end

    lib.callback(resName..':impound', false, function(res)
        if res and res.ok then
            DeleteVehicle(veh)
            notify("Véhicule mis en fourrière", "success")
        else
            notify("Impossible de mettre en fourrière", "error")
        end
    end, plate)
end)

-- ==============
-- Spawn peds + blips + zones
-- ==============
CreateThread(function()
    -- Garages
    for id, g in pairs(Config.Garages) do
        if g.enabled then
            local pedModel = (g.ped and g.ped.model) or Config.DefaultPedModel
            if g.ped and g.ped.coords then
                lib.requestModel(pedModel)
                local c = g.ped.coords
                local ped = CreatePed(0, pedModel, c.x, c.y, c.z - 1.0, c.w, false, true)
                SetEntityInvincible(ped, true)
                FreezeEntityPosition(ped, true)
                SetBlockingOfNonTemporaryEvents(ped, true)

                lib.zones.sphere({
                    coords = vec3(c.x, c.y, c.z),
                    radius = 2.0,
                    onEnter = function() lib.showTextUI(('[E] Ouvrir %s'):format(g.label)) end,
                    onExit = function() lib.hideTextUI() end,
                    inside = function()
                        if IsControlJustReleased(0, 38) then
                            openGarageMenu(id, g)
                        end
                    end
                })
            end

            -- store zone (ranger)
            if g.store and g.store.coords then
                lib.zones.sphere({
                    coords = g.store.coords,
                    radius = g.store.radius or 4.0,
                    onEnter = function() lib.showTextUI('[E] Ranger le véhicule') end,
                    onExit = function() lib.hideTextUI() end,
                    inside = function()
                        if IsControlJustReleased(0, 38) then
                            local ped = PlayerPedId()
                            local veh = GetVehiclePedIsIn(ped, false)
                            if veh == 0 then
                                notify("Tu dois être dans le véhicule pour ranger", "error")
                                return
                            end
                            local plate = trimPlate(GetVehicleNumberPlateText(veh))
                            local props = ESX.Game.GetVehicleProperties(veh)

                            lib.callback(resName..':store', false, function(res)
                                if res and res.ok then
                                    DeleteVehicle(veh)
                                    notify("Véhicule rangé", "success")
                                else
                                    notify("Impossible de ranger", "error")
                                end
                            end, plate, id, props)
                        end
                    end
                })
            end

            -- blip garage
            if g.blip and g.blip.enabled and g.blip.coords then
                local b = AddBlipForCoord(g.blip.coords.x, g.blip.coords.y, g.blip.coords.z)
                SetBlipSprite(b, g.blip.sprite or 357)
                SetBlipScale(b, g.blip.scale or 0.8)
                SetBlipAsShortRange(b, true)
                BeginTextCommandSetBlipName("STRING")
                AddTextComponentString(g.blip.name or g.label or "Garage")
                EndTextCommandSetBlipName(b)
            end
        end
    end

    -- Impounds
    for id, imp in pairs(Config.Impounds) do
        if imp.enabled then
            local pedModel = (imp.ped and imp.ped.model) or Config.DefaultPedModel
            if imp.ped and imp.ped.coords then
                lib.requestModel(pedModel)
                local c = imp.ped.coords
                local ped = CreatePed(0, pedModel, c.x, c.y, c.z - 1.0, c.w, false, true)
                SetEntityInvincible(ped, true)
                FreezeEntityPosition(ped, true)
                SetBlockingOfNonTemporaryEvents(ped, true)

                lib.zones.sphere({
                    coords = vec3(c.x, c.y, c.z),
                    radius = 2.0,
                    onEnter = function() lib.showTextUI(('[E] Ouvrir %s'):format(imp.label)) end,
                    onExit = function() lib.hideTextUI() end,
                    inside = function()
                        if IsControlJustReleased(0, 38) then
                            openImpoundMenu(id, imp)
                        end
                    end
                })
            end

            if imp.blip and imp.blip.enabled and imp.blip.coords then
                local b = AddBlipForCoord(imp.blip.coords.x, imp.blip.coords.y, imp.blip.coords.z)
                SetBlipSprite(b, imp.blip.sprite or 524)
                SetBlipScale(b, imp.blip.scale or 0.8)
                SetBlipAsShortRange(b, true)
                BeginTextCommandSetBlipName("STRING")
                AddTextComponentString(imp.blip.name or imp.label or "Fourrière")
                EndTextCommandSetBlipName(b)
            end
        end
    end
end)