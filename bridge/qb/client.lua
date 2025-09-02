local QBCore = exports["qb-core"]:GetCoreObject()
local Bridge = {}

---@return table
function Bridge.getPlayerInfo()
    local player = QBCore.Functions.GetPlayerData() or {}
    return {
        firstName = player.charinfo.firstname,
        lastName = player.charinfo.lastname,
        job = player.job.name,
        jobLabel = player.job.label,
        callsign = player.metadata.callsign,
        img = player.metadata.img or "user.jpg",
        isBoss = player.job.isboss
    }
end

---@param job string
---@return boolean
function Bridge.hasAccess(job)
    return config.policeAccess[job] or config.fireAccess[job]
end

---@return string
function Bridge.rankName()
    local player = QBCore.Functions.GetPlayerData()
    return player.job.grade.name or ""
end

---@param id number
---@param info table
---@return table
--- info is from returned profiles in server.lua
function Bridge.getCitizenInfo(id, info)
    return {
        img = info.img or "user.jpg",
        characterId = id,
        firstName = info.firstName,
        lastName = info.lastName,
        dob = info.dob,
        gender = info.gender,
        phone = info.phone,
        ethnicity = info.ethnicity
    }
end

function Bridge.getRanks(job)
    local jobGrades = QBCore.Shared.Jobs[job] and QBCore.Shared.Jobs[job].grades or nil
    if not jobGrades then return end

    local options = {}
    for grade, info in pairs(jobGrades) do
        options[#options + 1] = {
            value = tonumber(grade),
            label = info.name
        }
    end
    table.sort(options, function(a, b) return a.value < b.value end)

    return options, job
end

AddEventHandler("QBCore:Client:OnPlayerUnload", function()
    TriggerServerEvent("ND_MDT:qb:server:playerUnloaded")
end)

if GetResourceState("qb-inventory") == "started" then
    RegisterNetEvent("ND_MDT:qb:client:useTablet")
    AddEventHandler("ND_MDT:qb:client:useTablet", function()
        if not exports["qb-inventory"]:HasItem("mdt", 1) then return end
        exports["ND_MDT"]:useTablet()
    end)
end

-- Waypoint event for house locations
RegisterNetEvent("ND_MDT:setWaypoint")
AddEventHandler("ND_MDT:setWaypoint", function(x, y)
    local playerInfo = Bridge.getPlayerInfo()
    if not Bridge.hasAccess(playerInfo.job) then
        QBCore.Functions.Notify('You do not have access to this command', 'error')
        return
    end

    SetNewWaypoint(x, y)
end)

return Bridge