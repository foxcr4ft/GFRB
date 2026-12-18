--!strict
-- Technical envelope only. No catalog, class defaults or gameplay rules are supplied.
local Envelope = {}

local MAX_INTEGER = 9007199254740991

local function integer(value: any, minimum: number): boolean
    return type(value) == "number" and value >= minimum and value <= MAX_INTEGER and value % 1 == 0
end

local function nonempty(value: any): boolean
    return type(value) == "string" and #value > 0 and utf8.len(value) ~= nil
end

local function onlyKeys(value: any, allowed: { [string]: boolean }): boolean
    if type(value) ~= "table" then return false end
    for key in pairs(value) do
        if type(key) ~= "string" or not allowed[key] then return false end
    end
    return true
end

local function copy(value: any): any
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copy(item) end
    return result
end

-- Conservative bound for JSON-compatible trees, not a substitute for platform JSONEncode
-- and measured datastore payload sizes. Strings allow up to six bytes per source byte.
local function scan(value: any, limits: any): (boolean, string?)
    local visiting = {}
    local nodes, bytes = 0, 0
    local function walk(item: any, depth: number): string?
        nodes += 1
        if nodes > limits.maxNodes or depth > limits.maxDepth then return "STRUCTURAL_LIMIT" end
        local kind = type(item)
        if kind == "string" then
            if utf8.len(item) == nil then return "INVALID_UTF8" end
            bytes += 2 + 6 * #item
        elseif kind == "number" then
            if item ~= item or math.abs(item) == math.huge then return "INVALID_NUMBER" end
            bytes += 32
        elseif kind == "boolean" then
            bytes += 5
        elseif kind == "table" then
            if getmetatable(item) ~= nil or visiting[item] then return "INVALID_TABLE" end
            visiting[item] = true
            bytes += 2
            local arrayCount, maxIndex, mapCount = 0, 0, 0
            for key, child in pairs(item) do
                bytes += 1
                if type(key) == "string" then
                    if utf8.len(key) == nil then return "INVALID_UTF8" end
                    mapCount += 1
                    bytes += 3 + 6 * #key
                elseif integer(key, 1) then
                    arrayCount += 1
                    maxIndex = math.max(maxIndex, key)
                else
                    return "INVALID_KEY"
                end
                if bytes > limits.maxBytes then return "SIZE_LIMIT" end
                local problem = walk(child, depth + 1)
                if problem then return problem end
            end
            if arrayCount > 0 and (mapCount > 0 or maxIndex ~= arrayCount) then
                return "MIXED_OR_SPARSE_ARRAY"
            end
            visiting[item] = nil
        else
            return "UNSUPPORTED_TYPE"
        end
        if bytes > limits.maxBytes then return "SIZE_LIMIT" end
        return nil
    end
    local reason = walk(value, 1)
    return reason == nil, reason
end

local recordKeys = { schemaVersion = true, revision = true, updatedAt = true,
    lastOperationId = true, session = true, payload = true }
local sessionKeys = { lockEpoch = true, jobId = true, sessionToken = true, expiresAt = true }
local payloadKeys = { ownerUserId = true, characters = true }

function Envelope.new(options: any?)
    local config = options or {}
    -- Temporary conservative test/engineering limits, NOT approved gameplay/storage maxima.
    local limits = {
        maxDepth = config.maxDepth or 16,
        maxNodes = config.maxNodes or 4096,
        maxBytes = config.maxBytes or 65536,
    }
    for _, limit in pairs(limits) do assert(integer(limit, 1), "Invalid envelope limit") end
    local policy = config.characterPolicy or function(_characterId: string, _record: any): boolean
        return false -- no real character schema/catalog approved for this module
    end
    local api = {}

    function api.isOwnerId(owner: any): boolean
        return integer(owner, 1)
    end

    function api.validatePayload(payload: any, owner: number): (boolean, string?)
        local ok, reason = scan(payload, limits)
        if not ok then return false, reason end
        if not onlyKeys(payload, payloadKeys) or payload.ownerUserId ~= owner
            or not integer(owner, 1) or type(payload.characters) ~= "table" then
            return false, "INVALID_OWNER_OR_PAYLOAD"
        end
        local occupied, count = {}, 0
        for characterId, character in pairs(payload.characters) do
            count += 1
            if count > 3 or not nonempty(characterId) or type(character) ~= "table"
                or not integer(character.slotIndex, 1) or character.slotIndex > 3
                or occupied[character.slotIndex] then
                return false, "INVALID_CHARACTER_INDEX"
            end
            occupied[character.slotIndex] = true
            -- Policy must be pure and is given a copy; by default all nonempty profiles fail closed.
            local called, accepted = pcall(policy, characterId, copy(character))
            if not called or accepted ~= true then return false, "UNSUPPORTED_CHARACTER_SCHEMA" end
        end
        return true, nil
    end

    function api.validate(record: any, owner: number): (boolean, string?)
        local ok, reason = scan(record, limits)
        if not ok then return false, reason end
        if type(record) ~= "table" or record.schemaVersion ~= 1 then
            return false, "UNSUPPORTED_SCHEMA"
        end
        if not onlyKeys(record, recordKeys) or not integer(record.revision, 1)
            or not integer(record.updatedAt, 0) or not nonempty(record.lastOperationId)
            or not onlyKeys(record.session, sessionKeys)
            or not integer(record.session.lockEpoch, 1) then
            return false, "INVALID_ENVELOPE"
        end
        local session = record.session
        local released = session.sessionToken == nil and session.jobId == nil and session.expiresAt == nil
        local acquired = nonempty(session.sessionToken) and nonempty(session.jobId)
            and integer(session.expiresAt, 1) and session.expiresAt > record.updatedAt
        if not released and not acquired then return false, "INVALID_SESSION" end
        return api.validatePayload(record.payload, owner)
    end

    function api.checkedCopy(record: any, owner: number): (any?, string?)
        local ok, reason = api.validate(record, owner)
        if not ok then return nil, reason end
        return copy(record), nil
    end

    function api.checkedPayload(payload: any, owner: number): (any?, string?)
        local ok, reason = api.validatePayload(payload, owner)
        if not ok then return nil, reason end
        return copy(payload), nil
    end

    function api.newPayload(owner: number): any
        assert(api.isOwnerId(owner), "Invalid owner")
        return { ownerUserId = owner, characters = {} }
    end

    -- A standalone migration utility for explicit, version-by-version pure transformations.
    -- No production legacy migrations are registered; session loading accepts schema 1 only.
    function api.migrate(raw: any, target: number, migrations: any): (any?, string?)
        local valid, reason = scan(raw, limits)
        if not valid then return nil, reason end
        if type(raw) ~= "table" or not integer(raw.schemaVersion, 1)
            or not integer(target, 1) or raw.schemaVersion > target then
            return nil, "UNSUPPORTED_SCHEMA"
        end
        local candidate = copy(raw)
        while candidate.schemaVersion < target do
            local version = candidate.schemaVersion
            if type(migrations[version]) ~= "function" then return nil, "MISSING_MIGRATION" end
            local success, nextRecord = pcall(migrations[version], copy(candidate))
            if not success or type(nextRecord) ~= "table" or nextRecord.schemaVersion ~= version + 1 then
                return nil, "MIGRATION_FAILED"
            end
            valid, reason = scan(nextRecord, limits)
            if not valid then return nil, reason end
            candidate = copy(nextRecord)
        end
        return candidate, nil -- caller must validate destination schema before any write
    end

    return table.freeze(api)
end

return table.freeze(Envelope)
