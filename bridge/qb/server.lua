local QBCore = exports["qb-core"]:GetCoreObject()
local Bridge = {}

-- Framework-specific character unload handler
function Bridge.onCharacterUnloaded(callback)
    RegisterNetEvent("ND_MDT:qb:server:playerUnloaded")
    AddEventHandler("ND_MDT:qb:server:playerUnloaded", callback)
end

SetTimeout(500, function()
    local fileLocations = {
        "bridge/qb/database/bolos.sql",
        "bridge/qb/database/records.sql",
        "bridge/qb/database/reports.sql",
        "bridge/qb/database/weapons.sql",
        "bridge/qb/database/improvements.sql"
    }

    local resourceName = GetCurrentResourceName()
    for _, fileLocation in ipairs(fileLocations) do
        local file = LoadResourceFile(resourceName, fileLocation)
        if not file then return end

        MySQL.query(file)
        Wait(100)
    end
end)

local function getPlayerSource(id)
    local player = QBCore.Functions.GetPlayerByCitizenId(id)
    return player and player.PlayerData.source or false
end

local function queryDatabaseProfiles(first, last)
    local result = MySQL.query.await("SELECT * FROM players")
    local profiles = {}
    for i = 1, #result do
        local item = result[i]
        local metadata = json.decode(item.metadata)
        local charinfo = json.decode(item.charinfo)
        local firstname = (charinfo.firstname or ""):lower()
        local lastname = (charinfo.lastname or ""):lower()

        if first ~= "" and firstname:find(first) or last ~= "" and lastname:find(last) then
            profiles[item.citizenid] = {
                firstName = charinfo.firstname,
                lastName = charinfo.lastname,
                dob = charinfo.birthdate,
                gender = charinfo.gender == 0 and "Male" or "Female",
                phone = charinfo.phone,
                id = getPlayerSource(item.citizenid),
                img = metadata.img or "user.jpg",
                ethnicity = charinfo.nationality
            }
        end
    end
    return profiles
end

---@param src number
---@param first string|nil
---@param last string|nil
---@return table
function Bridge.nameSearch(src, first, last)
    local player = QBCore.Functions.GetPlayer(src)
    if not config.policeAccess[player.PlayerData.job.name] then return {} end

    local profiles = {}
    local firstname = (first or ""):lower()
    local lastname = (last):lower()
    local data = queryDatabaseProfiles(firstname, lastname)

    for k, v in pairs(data) do
        profiles[k] = v
    end

    return profiles
end

local function findCharacterById(id)
    local player = QBCore.Functions.GetPlayerByCitizenId(id)
    if player then
        return {
            citizenid = player.PlayerData.citizenid,
            firstname = player.PlayerData.charinfo.firstname,
            lastname = player.PlayerData.charinfo.lastname,
            dob = player.PlayerData.charinfo.birthdate,
            gender = player.PlayerData.charinfo.gender,
            phone = player.PlayerData.charinfo.phone,
            source = player.PlayerData.source,
            metadata = player.PlayerData.metadata
        }
    end

    -- If player is not online, query database
    local result = MySQL.query.await("SELECT * FROM players WHERE citizenid = ?", {id})
    if result and result[1] then
        local item = result[1]
        local charinfo = json.decode(item.charinfo) or {}
        local metadata = json.decode(item.metadata) or {}
        return {
            citizenid = item.citizenid,
            firstname = charinfo.firstname,
            lastname = charinfo.lastname,
            dob = charinfo.birthdate,
            gender = charinfo.gender,
            phone = charinfo.phone,
            source = nil,
            metadata = metadata
        }
    end

    return nil
end

---@param source number
---@param characterSearched number
---@return table
function Bridge.characterSearch(source, characterSearched)
    local player = QBCore.Functions.GetPlayer(source)
    if not config.policeAccess[player.PlayerData.job.name] then return {} end

    local profiles = {}
    local item = findCharacterById(characterSearched)

    if not item then
        return profiles
    end

    profiles[item.citizenid] = {
        firstName = item.firstname,
        lastName = item.lastname,
        dob = item.dob,
        gender = item.gender == 0 and "Male" or "Female",
        phone = item.phone,
        id = item.source,
        img = item.metadata.img or "user.jpg",
        ethnicity = item.metadata.ethnicity or "Unknown"
    }

    return profiles
end

---@param src number
---@return table
function Bridge.getPlayerInfo(src)
    local player = QBCore.Functions.GetPlayer(src) or {}
    return {
        firstName = player.PlayerData.charinfo.firstname or "",
        lastName = player.PlayerData.charinfo.lastname or "",
        job = player.PlayerData.job.name or "",
        jobLabel = player.PlayerData.job.label or "",
        callsign = player.PlayerData.metadata.callsign or "",
        img = player.PlayerData.metadata.img or "user.jpg",
        characterId = player.PlayerData.citizenid
    }
end

local function getVehicleCharacter(owner)
    local item = findCharacterById(owner)
    if item then
        return {
            firstName = item.firstname,
            lastName = item.lastname,
            characterId = item.citizenid
        }
    end
    return nil
end

local function queryDatabaseVehicles(find, findData)
    local query = ("SELECT * FROM player_vehicles WHERE %s = ?"):format(find)
    local result = MySQL.query.await(query, {findData})
    local vehicles = {}
    local character = find == "citizenid" and getVehicleCharacter(findData)

    for i = 1, #result do
        local item = result[i]
        if find == "plate" then
            character = getVehicleCharacter(item.citizenid)
        end

        local mods = item.mods and json.decode(item.mods) or {}

        local modelName = item.vehicle or "Unknown"
        local vehicleData = QBCore.Shared.Vehicles[modelName:lower()]
        local displayName = vehicleData and vehicleData.name or modelName
        local brand = vehicleData and vehicleData.brand or "Unknown"
        local category = vehicleData and vehicleData.category or "Unknown"

        vehicles[item.id] = {
            id = item.id,
            plate = item.plate,
            color = mods.color1 or "Unknown",
            make = brand,
            model = displayName,
            class = category,
            stolen = item.stolen,
            character = character,
            vehicle = item.vehicle,
            garage = item.garage,
            state = item.state,
            fuel = item.fuel,
            engine = item.engine,
            body = item.body,
            mods = mods
        }
    end
    return vehicles
end

---@param src number
---@param searchBy string
---@param data number|string
---@return table
function Bridge.viewVehicles(src, searchBy, data)
    local player = QBCore.Functions.GetPlayer(src)
    if not config.policeAccess[player.PlayerData.job.name] then return {} end

    local vehicles = {}
    if searchBy == "plate" then
        local data = queryDatabaseVehicles("plate", data)
        for k, v in pairs(data) do
            vehicles[k] = v
        end
    elseif searchBy == "owner" then
        local data = queryDatabaseVehicles("citizenid", data)
        for k, v in pairs(data) do
            vehicles[k] = v
        end
    end
    return vehicles
end

---@param id number
---@return table
function Bridge.getProperties(id)
    if GetResourceState("qb-houses") ~= "started" then
        return {}
    end

    local adresses = {}
    local result = MySQL.query.await("SELECT house FROM player_houses WHERE citizenid = ?", {id})
    if not result or not result[1] then return adresses end
    for _, house in pairs(result) do
        adresses[#adresses+1] = house.house
    end
    return adresses
end

-- Helper function to get table keys
local function table_keys(t)
    local keys = {}
    for k, v in pairs(t) do
        keys[#keys+1] = k
    end
    return keys
end

---@param id number
---@return table
function Bridge.getLicenses(id)
    --[[ info in a license.
        {
            type = string (driver, weapon, hunting, etc),
            status = string (valid, expired, suspended, etc),
            issued = timestamp,
            expires = timestamp,
            identifier = in ND it's a 16 character identifier including letters and numbers.
        }
    ]]

    --print('[MDT] getLicenses called for citizenid:', id)

    local result = MySQL.query.await("SELECT `metadata` FROM players WHERE citizenid = ?", {id})
    if not result or not result[1] then
        --print('[MDT] Player not found in database for citizenid:', id)
        return {}
    end

    local metadata = json.decode(result[1].metadata) or {}
    --print('[MDT] Metadata loaded, keys:', json.encode(table_keys(metadata)))

    -- Check if we already have MDT licenses stored and they are not empty
    local mdtLicenses = metadata.mdtLicenses
    if mdtLicenses and #mdtLicenses > 0 then
        --print('[MDT] Found existing mdtLicenses, count:', #mdtLicenses)
        return mdtLicenses
    end

    -- Convert QBCore licenses to MDT format if no MDT licenses exist
    local rawLicenses = metadata.licences or {}
    --print('[MDT] Converting QBCore licenses to MDT format. Raw licenses:', json.encode(rawLicenses))

    local licenses = {}

    for licenseType, hasLicense in pairs(rawLicenses) do
        --print('[MDT] Processing license:', licenseType, hasLicense)
        -- Create a consistent identifier based on citizenid and license type
        local identifier = string.format("%s_%s", id, licenseType)

        licenses[#licenses + 1] = {
            type = licenseType,
            status = hasLicense and "valid" or "expired",
            issued = os.time(),
            expires = hasLicense and (os.time() + (365 * 24 * 60 * 60)) or (os.time() - (365 * 24 * 60 * 60)),
            identifier = identifier
        }
    end

    --print('[MDT] Created licenses count:', #licenses)

    -- Store the converted licenses in metadata for future use
    if #licenses > 0 then
        metadata.mdtLicenses = licenses
        MySQL.update.await("UPDATE players SET metadata = ? WHERE citizenid = ?", {
            json.encode(metadata),
            id
        })
        --print('[MDT] Stored mdtLicenses in database')
    else
        --print('[MDT] No licenses found to store')
    end

    return licenses
end



---@param characterId number
---@param licenseIdentifier string
---@param newLicenseStatus string
function Bridge.editPlayerLicense(characterId, licenseIdentifier, newLicenseStatus)
    --print('[MDT] editPlayerLicense called:', characterId, licenseIdentifier, newLicenseStatus)

    local player = QBCore.Functions.GetPlayerByCitizenId(characterId)

    if player then
        -- Player is online, but need to get fresh metadata from database
        --print('[MDT] Player is online, loading fresh metadata from database')
        local result = MySQL.query.await("SELECT metadata FROM players WHERE citizenid = ?", {characterId})
        if not result or not result[1] then
            --print('[MDT] Failed to load metadata from database')
            return
        end

        local metadata = json.decode(result[1].metadata) or {}
        local mdtLicenses = metadata.mdtLicenses or {}

        --print('[MDT] Fresh mdtLicenses count from database:', #mdtLicenses)

        -- Find and update license by identifier
        local found = false
        local licenseType = nil
        for i, license in ipairs(mdtLicenses) do
            if license.identifier == licenseIdentifier then
                --print('[MDT] Found license to update:', license.type, 'from', license.status, 'to', newLicenseStatus)
                mdtLicenses[i].status = newLicenseStatus
                licenseType = license.type
                found = true
                break
            end
        end

        if not found then
            --print('[MDT] License not found with identifier:', licenseIdentifier)
        else
            -- Also update QBCore licences system
            local licences = metadata.licences or {}
            if licenseType then
                -- valid = true, expired/suspended = false
                licences[licenseType] = (newLicenseStatus == "valid")
                metadata.licences = licences
                --print('[MDT] Updated QBCore licences:', licenseType, '=', licences[licenseType])
            end
        end

        -- Update both database and player memory
        metadata.mdtLicenses = mdtLicenses
        MySQL.update.await("UPDATE players SET metadata = ? WHERE citizenid = ?", {
            json.encode(metadata),
            characterId
        })
        player.Functions.SetPlayerData("metadata", metadata)
        --print('[MDT] Metadata updated in both database and player memory')
    else
        -- Player is offline, update database
        --print('[MDT] Player is offline, updating database')
        local result = MySQL.query.await("SELECT metadata FROM players WHERE citizenid = ?", {characterId})
        if result and result[1] then
            local metadata = json.decode(result[1].metadata) or {}
            local mdtLicenses = metadata.mdtLicenses or {}

            --print('[MDT] Offline - Current mdtLicenses count:', #mdtLicenses)

            -- Find and update license by identifier
            local found = false
            local licenseType = nil
            for i, license in ipairs(mdtLicenses) do
                if license.identifier == licenseIdentifier then
                    --print('[MDT] Found offline license to update:', license.type, 'from', license.status, 'to', newLicenseStatus)
                    mdtLicenses[i].status = newLicenseStatus
                    licenseType = license.type
                    found = true
                    break
                end
            end

            if not found then
                --print('[MDT] Offline license not found with identifier:', licenseIdentifier)
            else
                -- Also update QBCore licences system for offline player
                local licences = metadata.licences or {}
                if licenseType then
                    -- valid = true, expired/suspended = false
                    licences[licenseType] = (newLicenseStatus == "valid")
                    metadata.licences = licences
                    --print('[MDT] Updated offline QBCore licences:', licenseType, '=', licences[licenseType])
                end
            end

            -- Update metadata
            metadata.mdtLicenses = mdtLicenses
            MySQL.update.await("UPDATE players SET metadata = ? WHERE citizenid = ?", {
                json.encode(metadata),
                characterId
            })
            --print('[MDT] Database updated for offline player')
        end
    end
end

---@param characterId number
---@param fine number
---@param source number
function Bridge.createInvoice(characterId, fine, source)
    -- Get the police player who is creating the invoice
    local policePlayer = QBCore.Functions.GetPlayer(source)
    if not policePlayer then return false end

    -- Get the target player (can be offline)
    local targetPlayer = QBCore.Functions.GetPlayerByCitizenId(characterId)

    if not targetPlayer then
        -- Player is offline, still create invoice in database
        local result = MySQL.query.await("SELECT charinfo FROM players WHERE citizenid = ?", {characterId})
        if result and result[1] then
            -- Insert invoice into phone_invoices table
            MySQL.insert('INSERT INTO phone_invoices (citizenid, amount, society, sender, sendercitizenid) VALUES (?, ?, ?, ?, ?)', {
                characterId,
                fine,
                policePlayer.PlayerData.job.name,
                policePlayer.PlayerData.charinfo.firstname .. " " .. policePlayer.PlayerData.charinfo.lastname,
                policePlayer.PlayerData.citizenid
            })

            return true
        end
        return false
    else
        -- Player is online
        if fine and fine > 0 then
            -- Insert invoice into phone_invoices table
            MySQL.insert('INSERT INTO phone_invoices (citizenid, amount, society, sender, sendercitizenid) VALUES (?, ?, ?, ?, ?)', {
                targetPlayer.PlayerData.citizenid,
                fine,
                policePlayer.PlayerData.job.name,
                policePlayer.PlayerData.charinfo.firstname .. " " .. policePlayer.PlayerData.charinfo.lastname,
                policePlayer.PlayerData.citizenid
            })

            -- Refresh phone for online player
            TriggerClientEvent('qb-phone:RefreshPhone', targetPlayer.PlayerData.source)
            TriggerClientEvent('QBCore:Notify', targetPlayer.PlayerData.source, 'New Invoice Received')

            return true
        end
        return false
    end
end

---@param id number
---@param stolen boolean
---@param plate string
function Bridge.vehicleStolen(id, stolen, plate)
    MySQL.query("UPDATE `player_vehicles` SET `stolen` = ? WHERE `id` = ?", {stolen and 1 or 0, id})
end

---@return table
function Bridge.getStolenVehicles()
    local plates = {}
    local result = MySQL.query.await("SELECT `plate` FROM `player_vehicles` WHERE `stolen` = 1")
    for i = 1, #result do
        local veh = result[i]
        plates[#plates+1] = veh.plate
    end

    local bolos = MySQL.query.await("SELECT `data` FROM `nd_mdt_bolos` WHERE `type` = 'vehicle'")
    for i = 1, #bolos do
        local veh = bolos[i]
        local info = json.decode(veh.data) or {}
        if info.plate then
            plates[#plates+1] = info.plate
        end
    end

    return plates
end

---@param characterId number
function Bridge.getPlayerImage(characterId)
    local player = findCharacterById(characterId)
    return player and player.metadata and player.metadata.img or "user.jpg"
end

---@param characterId number
---@param key any
---@param value any
function Bridge.updatePlayerMetadata(source, characterId, key, value)
    local player = QBCore.Functions.GetPlayer(source)
    player.Functions.SetMetaData(key, value)
end

function Bridge.getRecords(id)
    local result = MySQL.query.await("SELECT records FROM nd_mdt_records WHERE `character` = ? LIMIT 1", {id})
    if not result or not result[1] then
        return {}, false
    end
    return json.decode(result[1].records), true
end

local function getPermsFromGroups(groups)
    -- QBCore doesn't use groups like ND, it uses job system
    -- This function might not be needed for QBCore but implementing for compatibility
    if groups and groups.job then
        return groups.job.name, groups.job
    end
    return nil, nil
end

local function filterEmployeeSearch(player, metadata, search)
    local toSearch = ("%s %s %s"):format(
        (player.PlayerData.charinfo.firstname or ""):lower(),
        (player.PlayerData.charinfo.lastname or ""):lower(),
        (metadata.callsign and tostring(metadata.callsign) or ""):lower()
    )

    if toSearch:find(search:lower()) then
        return true
    end
end

-- local function getPlayerSourceFromPlayers(players, id)
--     for src, info in pairs(players) do
--         if info.id == id then
--             return src
--         end
--     end
-- end

function Bridge.viewEmployees(src, search)
    local player = QBCore.Functions.GetPlayer(src)
    if not config.policeAccess[player.PlayerData.job.name] then return {} end

    local employees = {}
    local onlinePlayers = QBCore.Functions.GetQBPlayers()

    -- Check online players first
    for _, onlinePlayer in pairs(onlinePlayers) do
        if config.policeAccess[onlinePlayer.PlayerData.job.name] then
            local metadata = onlinePlayer.PlayerData.metadata
            if filterEmployeeSearch(onlinePlayer, metadata, search or "") then
                employees[#employees+1] = {
                    source = onlinePlayer.PlayerData.source,
                    charId = onlinePlayer.PlayerData.citizenid,
                    first = onlinePlayer.PlayerData.charinfo.firstname,
                    last = onlinePlayer.PlayerData.charinfo.lastname,
                    img = metadata.img or "user.jpg",
                    callsign = metadata.callsign or "NO CALLSIGN",
                    job = onlinePlayer.PlayerData.job.name,
                    jobInfo = {
                        grade = onlinePlayer.PlayerData.job.grade.level,
                        name = onlinePlayer.PlayerData.job.grade.name,
                        label = onlinePlayer.PlayerData.job.label,
                        rankName = onlinePlayer.PlayerData.job.grade.name
                    },
                    dob = onlinePlayer.PlayerData.charinfo.birthdate,
                    gender = onlinePlayer.PlayerData.charinfo.gender == 0 and "Male" or "Female",
                    phone = onlinePlayer.PlayerData.charinfo.phone
                }
            end
        end
    end

    -- Check offline players
    local result = MySQL.query.await("SELECT * FROM players")
    for i = 1, #result do
        local info = result[i]
        local charinfo = json.decode(info.charinfo) or {}
        local job = json.decode(info.job) or {}
        local metadata = json.decode(info.metadata) or {}

        if config.policeAccess[job.name] then
            -- Check if player is not already added (online)
            local alreadyAdded = false
            for _, emp in pairs(employees) do
                if emp.charId == info.citizenid then
                    alreadyAdded = true
                    break
                end
            end

            if not alreadyAdded then
                local mockPlayer = {
                    PlayerData = {
                        charinfo = charinfo,
                        metadata = metadata
                    }
                }

                if filterEmployeeSearch(mockPlayer, metadata, search or "") then
                    employees[#employees+1] = {
                        charId = info.citizenid,
                        first = charinfo.firstname or "",
                        last = charinfo.lastname or "",
                        img = metadata.img or "user.jpg",
                        callsign = metadata.callsign or "NO CALLSIGN",
                        job = job.name or "Unknown",
                        jobInfo = {
                            grade = job.grade and job.grade.level or 0,
                            name = job.grade and job.grade.name or "Unknown",
                            label = job.label or "Unknown",
                            rankName = job.grade and job.grade.name or "Unknown"
                        },
                        dob = charinfo.birthdate or "",
                        gender = charinfo.gender == 0 and "Male" or "Female",
                        phone = charinfo.phone
                    }
                end
            end
        end
    end

    return employees
end

function Bridge.employeeUpdateCallsign(src, charid, callsign)
    local player = QBCore.Functions.GetPlayer(src)
    if not player then
        return false, "An issue occurred, try again later!"
    end

    if not tonumber(callsign) then
        return false, "Callsign must be a number!"
    end

    callsign = tostring(callsign)
    if not callsign then
        return false, "Incorrect callsign"
    end

    charid = tostring(charid) -- QBCore uses string citizenid
    if not charid then
        return false, "Employee not found!"
    end

    -- Check if target player is online
    local targetPlayer = QBCore.Functions.GetPlayerByCitizenId(charid)
    if targetPlayer then
        -- Player is online, update directly
        targetPlayer.Functions.SetMetaData("callsign", callsign)
        return callsign
    else
        -- Player is offline, update database
        local result = MySQL.query.await("SELECT metadata FROM players WHERE citizenid = ?", {charid})
        if result and result[1] then
            local metadata = json.decode(result[1].metadata) or {}
            metadata.callsign = callsign

            MySQL.update.await("UPDATE players SET metadata = ? WHERE citizenid = ?", {
                json.encode(metadata),
                charid
            })
            return callsign
        else
            return false, "Employee not found"
        end
    end
end

function Bridge.updateEmployeeRank(src, update)
    local player = QBCore.Functions.GetPlayer(src)
    if not player then
        return false, "An issue occurred, try again later!"
    end

    local playerJob = player.PlayerData.job
    local newRank = tonumber(update.newRank)
    if not newRank then
        return false, "Invalid rank!"
    end

    local charid = tostring(update.charid)
    if not charid then
        return false, "Employee not found!"
    end

    -- Check if target player is online
    local targetPlayer = QBCore.Functions.GetPlayerByCitizenId(charid)
    if targetPlayer then
        -- Player is online, update directly
        if targetPlayer.Functions.SetJob(update.job, newRank) then
            return targetPlayer.PlayerData.job.grade.name
        else
            return false, "Failed to update rank!"
        end
    else
        -- Player is offline, update database
        local result = MySQL.query.await("SELECT job FROM players WHERE citizenid = ?", {charid})
        if result and result[1] then
            local job = json.decode(result[1].job) or {}
            job.grade = job.grade or {}
            job.grade.level = newRank

            -- You might need to get the grade name from QBCore shared jobs config
            -- For now, using a basic approach
            job.grade.name = "Rank " .. newRank

            MySQL.update.await("UPDATE players SET job = ? WHERE citizenid = ?", {
                json.encode(job),
                charid
            })
            return job.grade.name
        else
            return false, "Employee not found!"
        end
    end
end

function Bridge.removeEmployeeJob(src, charid)
    local player = QBCore.Functions.GetPlayer(src)
    if not player then
        return false, "An issue occurred, try again later!"
    end

    charid = tostring(charid)
    if not charid then
        return false, "Employee not found!"
    end

    -- Check if target player is online
    local targetPlayer = QBCore.Functions.GetPlayerByCitizenId(charid)
    if targetPlayer then
        -- Player is online, set to unemployed
        if targetPlayer.Functions.SetJob("unemployed", 0) then
            return true
        else
            return false, "Failed to remove job!"
        end
    else
        -- Player is offline, update database
        local unemployedJob = {
            name = "unemployed",
            label = "Civilian",
            payment = 10,
            onduty = false,
            isboss = false,
            grade = {
                name = "Freelancer",
                level = 0,
                isboss = false,
                payment = 10
            },
            type = "none"
        }

        MySQL.update.await("UPDATE players SET job = ? WHERE citizenid = ?", {
            json.encode(unemployedJob),
            charid
        })
        return true
    end
end

function Bridge.invitePlayerToJob(src, target)
    local player = QBCore.Functions.GetPlayer(src)
    if not player.PlayerData.job.name then return end

    local targetPlayer = QBCore.Functions.GetPlayer(target)
    targetPlayer.Functions.SetJob(player.PlayerData.job.name, 0)
    return true
end

function Bridge.ComparePlates(plate1, plate2)
    return plate1:gsub("0", "O") == plate2:gsub("0", "O")
end

if GetResourceState("qb-inventory") == "started" then
    QBCore.Functions.CreateUseableItem("mdt", function(source, item)
        local Player = QBCore.Functions.GetPlayer(source)
        if not Player.Functions.GetItemByName(item.name) then return end

        TriggerClientEvent("ND_MDT:qb:client:useTablet", source)
    end)
end

if GetResourceState("qb-houses") == "started" then
    RegisterCommand("sethouselocation", function(source, args, rawCommand)
        local player = QBCore.Functions.GetPlayer(source)
        if not config.policeAccess[player.PlayerData.job.name] then
            TriggerClientEvent('QBCore:Notify', source, 'You do not have access to this command', 'error')
            return
        end

        if not args[1] then
            TriggerClientEvent('QBCore:Notify', source, 'Usage: /sethouselocation [house name]', 'error')
            return
        end

        local houseName = string.lower(table.concat(args, " "))

        print(houseName)
        local houseData = MySQL.query.await('SELECT coords FROM houselocations WHERE name = ?', {houseName})
        print(json.encode(houseData))

        if not houseData or #houseData == 0 then
            TriggerClientEvent('QBCore:Notify', source, 'House not found: ' .. houseName, 'error')
            return
        end

        local coords = json.decode(houseData[1].coords)
        if not coords or not coords.enter then
            TriggerClientEvent('QBCore:Notify', source, 'Invalid house coordinates', 'error')
            return
        end

        TriggerClientEvent('ND_MDT:setWaypoint', source, coords.enter.x, coords.enter.y)
        TriggerClientEvent('QBCore:Notify', source, 'Waypoint set for house: ' .. houseName, 'success')
    end)
end

return Bridge