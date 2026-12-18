--!strict
-- Server-side character identity and slot operations. Dependencies are supplied by the caller.
local CharacterSlots = {}

local MAX_INTEGER = 9007199254740991
local REQUIRED_LEVEL = { [2] = 25, [3] = 80 }
local CHARACTER_FIELDS = { slotIndex = true, classId = true, presentation = true, level = true }

local function validId(value: any): boolean
    return type(value) == "string" and #value > 0 and utf8.len(value) ~= nil
end

local function validSlot(slot: any): boolean
    return type(slot) == "number" and slot >= 1 and slot <= 3 and slot % 1 == 0
end

local function allowedAppearance(isAppearanceAllowed: any, classId: any, presentation: any): boolean
    return validId(classId) and (presentation == "Masculine" or presentation == "Feminine")
        and isAppearanceAllowed(classId, presentation) == true
end

-- Opt in through Envelope.new. Other persistence consumers keep their own character policy.
function CharacterSlots.characterPolicy(isAppearanceAllowed: any)
    assert(type(isAppearanceAllowed) == "function", "Appearance catalog required")
    return function(characterId: string, character: any): boolean
        if not validId(characterId) or type(character) ~= "table" then return false end
        for key in pairs(character) do
            if not CHARACTER_FIELDS[key] then return false end
        end
        local level = character.level
        return validSlot(character.slotIndex) and type(level) == "number" and level >= 1
            and level <= MAX_INTEGER and level % 1 == 0
            and allowedAppearance(isAppearanceAllowed, character.classId, character.presentation)
    end
end

local function characterView(characterId: string, character: any): any
    return {
        characterId = characterId, slotIndex = character.slotIndex, classId = character.classId,
        presentation = character.presentation, level = character.level,
    }
end

local function projectSlots(characters: any): any
    local occupied = {}
    local highestLevel = 0
    for characterId, character in pairs(characters) do
        occupied[character.slotIndex] = characterView(characterId, character)
        highestLevel = math.max(highestLevel, character.level)
    end

    local slots = {}
    for slot = 1, 3 do
        local occupant = occupied[slot]
        local requiredLevel = REQUIRED_LEVEL[slot]
        local eligible = requiredLevel == nil or highestLevel >= requiredLevel
        slots[slot] = {
            slotIndex = slot, character = occupant, requiredLevel = requiredLevel,
            state = if occupant then "OCCUPIED" elseif eligible then "AVAILABLE" else "LOCKED",
        }
    end
    return slots
end

-- Owner arguments must come from authenticated server context. Catalog and trade
-- predicates are synchronous, and newCharacterId supplies a fresh globally unique ID.
function CharacterSlots.new(sessions: any, options: any)
    assert(type(sessions.getSnapshot) == "function" and type(sessions.commitPayload) == "function", "Session service required")
    assert(type(options.isAppearanceAllowed) == "function" and type(options.newCharacterId) == "function"
        and type(options.canDelete) == "function", "Character dependencies required")
    local isAppearanceAllowed, newCharacterId, canDelete = options.isAppearanceAllowed, options.newCharacterId, options.canDelete
    local service = {}

    function service.list(owner: number): (any?, string?)
        local record = sessions.getSnapshot(owner)
        if not record then return nil, "NOT_READY" end
        return { revision = record.revision, slots = projectSlots(record.payload.characters) }, nil
    end

    function service.create(owner: number, revision: number, slot: number, classId: string, presentation: string): (any?, string?)
        if not validSlot(slot) then return nil, "INVALID_SLOT" end
        if not allowedAppearance(isAppearanceAllowed, classId, presentation) then return nil, "INVALID_APPEARANCE" end
        local record = sessions.getSnapshot(owner)
        if not record then return nil, "NOT_READY" end
        if record.revision ~= revision then return nil, "REVISION_CONFLICT" end
        local characters = record.payload.characters
        local state = projectSlots(characters)[slot].state
        if state ~= "AVAILABLE" then return nil, if state == "OCCUPIED" then "SLOT_OCCUPIED" else "SLOT_LOCKED" end
        local characterId = newCharacterId()
        if not validId(characterId) or characters[characterId] then return nil, "INVALID_CHARACTER_ID" end
        characters[characterId] = { slotIndex = slot, classId = classId, presentation = presentation, level = 1 }
        return sessions.commitPayload(owner, revision, record.payload)
    end

    function service.select(owner: number, characterId: string): (any?, string?)
        local record = sessions.getSnapshot(owner)
        if not record then return nil, "NOT_READY" end
        if not validId(characterId) or not record.payload.characters[characterId] then return nil, "CHARACTER_NOT_FOUND" end
        local token, epoch = record.session.sessionToken, record.session.lockEpoch
        return table.freeze({
            getCharacter = function(): any?
                local current = sessions.getSnapshot(owner)
                if not current or current.session.sessionToken ~= token or current.session.lockEpoch ~= epoch then return nil end
                local character = current.payload.characters[characterId]
                return if character then characterView(characterId, character) else nil
            end,
        }), nil
    end

    function service.previewDelete(owner: number, characterId: string): (any?, string?)
        local record = sessions.getSnapshot(owner)
        if not record then return nil, "NOT_READY" end
        local characters = record.payload.characters
        local character = if validId(characterId) then characters[characterId] else nil
        if not character then return nil, "CHARACTER_NOT_FOUND" end
        characters[characterId] = nil
        return {
            revision = record.revision,
            character = characterView(characterId, character),
            slotsAfter = projectSlots(characters),
        }, nil
    end

    function service.delete(owner: number, revision: number, characterId: string): (any?, string?)
        local record = sessions.getSnapshot(owner)
        if not record then return nil, "NOT_READY" end
        if record.revision ~= revision then return nil, "REVISION_CONFLICT" end
        local characters = record.payload.characters
        if not validId(characterId) or not characters[characterId] then return nil, "CHARACTER_NOT_FOUND" end
        if canDelete(owner, characterId) ~= true then return nil, "DELETION_BLOCKED" end
        characters[characterId] = nil
        return sessions.commitPayload(owner, revision, record.payload)
    end

    return table.freeze(service)
end

return table.freeze(CharacterSlots)
