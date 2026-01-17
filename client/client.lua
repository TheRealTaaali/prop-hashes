local MAX_DIST = 8.0

local modelIndex = {}
local indexReady = false
local enabled = false

local function toUnsigned32(h)
    if type(h) ~= "number" then return h end
    if h < 0 then return h + 4294967296 end
    return h
end

local function toSigned32(u)
    if type(u) ~= "number" then return u end
    if u > 2147483647 then return u - 4294967296 end
    return u
end

local function resolveFromIndex(hash)
    if not indexReady then return nil end

    local u = toUnsigned32(hash)
    local s = toSigned32(u)

    -- try numeric keys
    local name = modelIndex[hash] or modelIndex[u] or modelIndex[s]
    if name then return name end

    -- try string keys (in case JSON keys stayed as strings)
    return modelIndex[tostring(hash)] or modelIndex[tostring(u)] or modelIndex[tostring(s)]
end

------------------------------------------------
-- UI
------------------------------------------------
local function drawText(x, y, text)
    SetTextFont(4)
    SetTextScale(0.35, 0.35)
    SetTextColour(255, 255, 255, 220)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText("STRING")
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

------------------------------------------------
-- Helpers
------------------------------------------------
local function normalizeName(name)
    if not name then return nil end
    name = tostring(name)
    if name == "" or name == "null" or name == "unknown" then
        return nil
    end
    return name
end

-- Convert native hash (may be signed) to unsigned 32-bit
local function toUnsigned32(h)
    if type(h) ~= "number" then return h end
    if h < 0 then return h + 4294967296 end
    return h
end

-- Convert unsigned 32-bit to signed 32-bit
local function toSigned32(u)
    if type(u) ~= "number" then return u end
    if u > 2147483647 then return u - 4294967296 end
    return u
end

------------------------------------------------
-- Load addon model index (JSON)
------------------------------------------------
CreateThread(function()
    local res = GetCurrentResourceName()
    print(("[prop_inspector] Loading data/model_index.json from resource: %s"):format(res))

    local raw = LoadResourceFile(res, "data/model_index.json")
    if not raw then
        print("^1[prop_inspector] data/model_index.json NOT FOUND^0")
        return
    end

    -- Strip UTF-8 BOM (PowerShell often writes BOM)
    raw = raw:gsub("^\239\187\191", "")

    local ok, data = pcall(json.decode, raw)
    if not ok or type(data) ~= "table" then
        print("^1[prop_inspector] Failed to decode data/model_index.json^0")
        return
    end

    -- Store BOTH numeric + string keys, and both signed + unsigned variants
    local added = 0
    for k, name in pairs(data) do
        local u = tonumber(k)
        if u and name then
            local s = toSigned32(u)

            modelIndex[u] = name
            modelIndex[s] = name
            modelIndex[tostring(u)] = name
            modelIndex[tostring(s)] = name
            added = added + 1
        end
    end

    indexReady = true
    print(("[prop_inspector] Loaded addon model index (%d base keys, multi-keyed)"):format(added))
end)

------------------------------------------------
-- Permissioned toggle command
-- Server decides if allowed (ACE or DB)
------------------------------------------------
RegisterCommand("propdebug", function()
    TriggerServerEvent("prop_inspector:toggleRequest")
end, false)

CreateThread(function()
    Wait(1500)
    TriggerEvent('chat:addSuggestion', '/propdebug', 'Toggle prop inspector (staff only)')
end)


RegisterNetEvent("prop_inspector:setEnabled", function(state)
    enabled = state == true
    print(("[prop_inspector] prop debug %s"):format(enabled and "ON" or "OFF"))
end)
--[[RegisterNetEvent("prop_inspector:setEnabled", function(state)
    if state == nil then
        enabled = not enabled
    else
        enabled = state
    end
    print(("[prop_inspector] propdebug %s"):format(enabled and "ON" or "OFF"))
end)--]]

RegisterNetEvent("prop_inspector:noPerm", function()
    print("^1[prop_inspector] No permission to use /propdebug^0")
end)

------------------------------------------------
-- Main loop (only runs while enabled)
------------------------------------------------
-- Main loop (only runs while enabled)
CreateThread(function()
    while true do
        if not enabled then
            Wait(250)
        else
            Wait(0)

            local ped = PlayerPedId()
            local camPos = GetGameplayCamCoord()
            local camRot = GetGameplayCamRot(2)

            -- Increase this temporarily for testing
            local distLimit = MAX_DIST or 6.0

            local pitch = camRot.x * math.pi / 180.0
            local yaw   = camRot.z * math.pi / 180.0

            local dir = vector3(
                -math.sin(yaw) * math.cos(pitch),
                 math.cos(yaw) * math.cos(pitch),
                 math.sin(pitch)
            )

            local dest = camPos + dir * distLimit

            -- NOTE: use -1 for "all" to make it hit more reliably
            local ray = StartShapeTestRay(
                camPos.x, camPos.y, camPos.z,
                dest.x, dest.y, dest.z,
                -1, ped, 0
            )

            local _, hit, hitCoords, _, entity = GetShapeTestResult(ray)

            local status = indexReady
                and "~g~addon index loaded~s~"
                or  "~y~addon index missing~s~"

            if hit == 1 and entity and entity ~= 0 and DoesEntityExist(entity) then
                local entCoords = GetEntityCoords(entity)
                local dist = #(entCoords - camPos)

                if dist <= distLimit then
                    local hash = GetEntityModel(entity)

                    local name = normalizeName(GetEntityArchetypeName(entity))
                    if not name then
                        name = resolveFromIndex(hash)
                    end

                    if not name then
                        name = "~r~(name not found)~s~"
                    end

                    drawText(
                        0.5, 0.88,
                        ("~b~Prop Debug~s~ (ON)\n%s\n~y~PROP:~s~ %s\n~b~HASH:~s~ %d  ~c~(0x%X)\n~g~DIST:~s~ %.2fm")
                        :format(status, name, hash, toUnsigned32(hash), dist)
                    )
                else
                    drawText(0.5, 0.90, ("~b~Prop Debug~s~ (ON)\n%s\n~y~Hit entity but too far (%.2fm > %.2fm)")
                        :format(status, dist, distLimit))
                end
            else
                -- Show why you see nothing
                drawText(0.5, 0.90,
                    ("~b~Prop Debug~s~ (ON)\n%s\n~c~No hit. Move closer / aim directly at prop.\n~c~MAX_DIST: %.1fm")
                    :format(status, distLimit)
                )
            end
        end
    end
end)


RegisterCommand("hashcheck", function(_, args)
    local model = args[1]
    if not model then
        print("^3Usage:^7 /hashcheck prop_name_here")
        return
    end

    local h = GetHashKey(model)
    local u = toUnsigned32(h)
    local found = modelIndex[h] or modelIndex[u] or modelIndex[tostring(h)] or modelIndex[tostring(u)]

    print(("[hashcheck] %s -> GetHashKey=%d unsigned=%d foundInIndex=%s")
        :format(model, h, u, found and ("YES ("..found..")") or "NO"))
end, false)

