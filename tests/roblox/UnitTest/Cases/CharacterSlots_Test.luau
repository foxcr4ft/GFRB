-- The suite uses an in-memory adapter, synthetic identities and a deterministic clock.
return function(t)
    local expect = t.expect
    local modules = t.modules
    local CharacterSlots = modules.PersistenceCharacterSlots
    local OWNER = 900000000101
    local OTHER = 900000000102
    local KEY = "u:900000000101"
    local CLASS = "synthetic-class"

    local function appearance(classId, presentation)
        return classId == CLASS and (presentation == "Masculine" or presentation == "Feminine")
    end

    local function fixture()
        local clock, sequence, characterSequence = 1000, 0, 0
        local store = { data = {}, faults = {}, calls = 0, writes = 0, budget = true }
        function store:UpdateAsync(key, callback)
            self.calls += 1
            local mode = table.remove(self.faults, 1)
            if mode == "before" then error("synthetic request failure") end
            if self.before then
                local hook = self.before
                self.before = nil
                hook()
            end
            local candidate = callback(self.data[key])
            if candidate ~= nil then
                self.data[key] = candidate
                self.writes += 1
            end
            if self.after then
                local hook = self.after
                self.after = nil
                hook()
            end
            if mode == "after" then error("synthetic response lost") end
            return candidate
        end

        local f = { store = store, deletionsAllowed = true }
        local envelope = modules.PersistenceEnvelope.new({
            characterPolicy = CharacterSlots.characterPolicy(appearance),
        })

        function f.advance(seconds)
            clock += seconds
        end

        function f.server(jobId)
            local session = modules.PersistenceSessionService.new(modules.PersistenceUpdateAdapter.new(store), envelope, {
                clock = function() return clock end,
                newId = function()
                    sequence += 1
                    return "operation-" .. sequence
                end,
                jobId = jobId,
                wait = function(seconds) f.advance(math.ceil(seconds)) end,
                random = function() return 0.5 end,
                canRequest = function() return store.budget end,
            })
            local hub = CharacterSlots.new(session, {
                isAppearanceAllowed = appearance,
                newCharacterId = function()
                    characterSequence += 1
                    return "character-" .. characterSequence
                end,
                canDelete = function() return f.deletionsAllowed end,
            })
            return session, hub
        end

        f.session, f.hub = f.server("synthetic-server-a")
        f.envelope = envelope
        return f
    end

    local function create(f, slot, owner)
        owner = owner or OWNER
        local view = f.hub.list(owner)
        local receipt = f.hub.create(owner, view.revision, slot, CLASS, "Feminine")
        expect.equal(receipt.status(), "CONFIRMED")
        return f.hub.list(owner).slots[slot].character.characterId
    end

    local function setLevel(f, characterId, level)
        local record = f.session.getSnapshot(OWNER)
        record.payload.characters[characterId].level = level
        expect.truthy(f.session.stagePayload(OWNER, record.payload))
        expect.truthy(f.session.save(OWNER))
    end

    local function remove(f, characterId)
        local preview = f.hub.previewDelete(OWNER, characterId)
        local receipt = f.hub.delete(OWNER, preview.revision, preview.character.characterId)
        expect.equal(receipt.status(), "CONFIRMED")
    end

    local function reject(value, reason, expected)
        expect.falsy(value)
        expect.equal(reason, expected)
    end

    -- A new account starts with one slot and an unloaded account exposes no actions.
    t.test("new account exposes only the initial slot after acquisition", function()
        local f = fixture()
        local view, reason = f.hub.list(OWNER)
        reject(view, reason, "NOT_READY")
        expect.equal(f.store.calls, 0)
        expect.truthy(f.session.open(OWNER))
        view = f.hub.list(OWNER)
        expect.equal(view.slots[1].state, "AVAILABLE")
        expect.equal(view.slots[2].state, "LOCKED")
        expect.equal(view.slots[3].state, "LOCKED")
        expect.equal(view.slots[2].requiredLevel, 25)
        expect.equal(view.slots[3].requiredLevel, 80)
    end)

    -- Corrupted identity is not replaced with a fresh account.
    t.test("corrupt ownership blocks the hub and preserves the stored record", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        expect.truthy(f.session.close(OWNER))
        local existing = f.store.data[KEY]
        existing.payload.ownerUserId = OTHER
        expect.falsy(f.session.open(OWNER))
        expect.falsy(f.hub.list(OWNER))
        expect.equal(f.store.data[KEY], existing)
        expect.equal(f.store.data[KEY].payload.ownerUserId, OTHER)
    end)

    -- Both milestones read authoritative character level, with inclusive bounds.
    t.test("levels 24 25 26 and 79 80 81 apply the two milestones", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local id = create(f, 1)
        for _, threshold in ipairs({ { 2, 25 }, { 3, 80 } }) do
            local slot, level = threshold[1], threshold[2]
            setLevel(f, id, level - 1)
            expect.equal(f.hub.list(OWNER).slots[slot].state, "LOCKED")
            setLevel(f, id, level)
            expect.equal(f.hub.list(OWNER).slots[slot].state, "AVAILABLE")
            setLevel(f, id, level + 1)
            expect.equal(f.hub.list(OWNER).slots[slot].state, "AVAILABLE")
        end
    end)

    -- Slot 3 does not depend on the occupancy of slot 2.
    t.test("slot three accepts creation while slot two is empty", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        setLevel(f, create(f, 1), 80)
        local id = create(f, 3)
        local view = f.hub.list(OWNER)
        expect.equal(view.slots[2].state, "AVAILABLE")
        expect.equal(view.slots[3].character.characterId, id)
        expect.equal(view.slots[3].character.level, 1)
    end)

    -- The occupied slot survives losing the character who qualified for it.
    t.test("occupied additional slot survives deleting the qualifying character", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local first = create(f, 1)
        setLevel(f, first, 80)
        local third = create(f, 3)
        remove(f, first)
        local view = f.hub.list(OWNER)
        expect.equal(view.slots[2].state, "LOCKED")
        expect.equal(view.slots[3].state, "OCCUPIED")
        expect.equal(f.hub.select(OWNER, third).getCharacter().characterId, third)
        remove(f, third)
        expect.equal(f.hub.list(OWNER).slots[3].state, "LOCKED")
    end)

    -- A character who already meets the milestone can reopen the deleted slot.
    t.test("removing either additional occupant immediately reopens its eligible slot", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        setLevel(f, create(f, 1), 80)
        local second, third = create(f, 2), create(f, 3)
        for slot, id in pairs({ [2] = second, [3] = third }) do
            local preview = f.hub.previewDelete(OWNER, id)
            expect.equal(preview.slotsAfter[slot].state, "AVAILABLE")
            remove(f, id)
            expect.equal(f.hub.list(OWNER).slots[slot].state, "AVAILABLE")
            expect.truthy(create(f, slot) ~= id)
        end
    end)

    -- Revisions and immutable IDs protect the replacement and the other account.
    t.test("old selections and delete confirmations cannot target a replacement or another owner", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        expect.truthy(f.session.open(OTHER))
        local original = create(f, 1)
        local selection = f.hub.select(OWNER, original)
        local stale = f.hub.previewDelete(OWNER, original)
        local other = create(f, 1, OTHER)
        local candidate, reason = f.hub.select(OTHER, original)
        reject(candidate, reason, "CHARACTER_NOT_FOUND")
        candidate, reason = f.hub.delete(OWNER, stale.revision, other)
        reject(candidate, reason, "CHARACTER_NOT_FOUND")
        remove(f, original)
        local replacement = create(f, 1)
        expect.truthy(replacement ~= original)
        expect.falsy(selection.getCharacter())
        candidate, reason = f.hub.delete(OWNER, stale.revision, original)
        reject(candidate, reason, "REVISION_CONFLICT")
        expect.equal(f.hub.list(OWNER).slots[1].character.characterId, replacement)
    end)

    -- Selection is scoped to the acquired lease even when the character survives.
    t.test("selections are invalid after releasing and reacquiring the account", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local id = create(f, 1)
        local selection = f.hub.select(OWNER, id)
        expect.truthy(selection.getCharacter())
        expect.truthy(f.session.close(OWNER))
        expect.truthy(f.session.open(OWNER))
        expect.falsy(selection.getCharacter())
        expect.equal(f.hub.select(OWNER, id).getCharacter().characterId, id)
    end)

    -- Validate slot, catalog and deletion policy before making a storage request.
    t.test("invalid inputs and a blocked deletion perform no storage calls", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local revision = f.hub.list(OWNER).revision
        local initialCalls = f.store.calls
        local result, reason = f.hub.create(OWNER, revision, 4, CLASS, "Feminine")
        reject(result, reason, "INVALID_SLOT")
        result, reason = f.hub.create(OWNER, revision, 1, "unknown", "Feminine")
        reject(result, reason, "INVALID_APPEARANCE")
        result, reason = f.hub.create(OWNER, revision, 3, CLASS, "Feminine")
        reject(result, reason, "SLOT_LOCKED")
        expect.equal(f.store.calls, initialCalls)
        local id = create(f, 1)
        local preview = f.hub.previewDelete(OWNER, id)
        f.deletionsAllowed = false
        local calls = f.store.calls
        result, reason = f.hub.delete(OWNER, preview.revision, id)
        reject(result, reason, "DELETION_BLOCKED")
        expect.equal(f.store.calls, calls)
    end)

    -- Structural validation preserves a unique position for every active identity.
    t.test("invalid levels and conflicting slot indexes cannot enter the aggregate", function()
        local f = fixture()
        local payload = f.envelope.newPayload(OWNER)
        local profile = { slotIndex = 1, level = 1, classId = CLASS, presentation = "Masculine" }
        payload.characters.first = profile
        expect.truthy(f.envelope.validatePayload(payload, OWNER))
        payload.characters.conflict = table.clone(profile)
        expect.falsy(f.envelope.validatePayload(payload, OWNER))
        payload.characters.conflict.slotIndex = 4
        expect.falsy(f.envelope.validatePayload(payload, OWNER))
        payload.characters.conflict = nil
        profile.level = 0
        expect.falsy(f.envelope.validatePayload(payload, OWNER))
        profile.level = 1
        profile.spriteLevel = 100
        expect.falsy(f.envelope.validatePayload(payload, OWNER))
    end)

    -- Simulate a second request arriving during the first request's write.
    t.test("concurrent creation for one slot can confirm only one character", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local revision = f.hub.list(OWNER).revision
        f.store.before = function()
            local competing, reason = f.hub.create(OWNER, revision, 1, CLASS, "Masculine")
            reject(competing, reason, "NOT_READY")
        end
        local receipt = f.hub.create(OWNER, revision, 1, CLASS, "Feminine")
        expect.equal(receipt.status(), "CONFIRMED")
        local retry, reason = f.hub.create(OWNER, revision, 1, CLASS, "Masculine")
        reject(retry, reason, "REVISION_CONFLICT")
        local _, stored = next(f.store.data[KEY].payload.characters)
        expect.equal(stored.presentation, "Feminine")
        expect.equal(f.hub.list(OWNER).revision, revision + 1)
    end)

    -- A lost response leaves the receipt pending; the original write is reconciled.
    t.test("lost create response confirms the original identity through autosave", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local revision = f.hub.list(OWNER).revision
        f.store.faults = { "after", "before", "before", "before", "before" }
        local receipt = f.hub.create(OWNER, revision, 1, CLASS, "Feminine")
        expect.equal(receipt.status(), "PENDING")
        expect.falsy(f.hub.list(OWNER))
        local committedId = next(f.store.data[KEY].payload.characters)
        expect.truthy(committedId)
        local early = receipt.retry()
        expect.equal(early, "PENDING")
        f.advance(30)
        expect.truthy(f.session.tick(OWNER))
        expect.equal(receipt.status(), "CONFIRMED")
        expect.equal(f.hub.list(OWNER).slots[1].character.characterId, committedId)
        expect.equal(f.hub.list(OWNER).revision, revision + 1)
    end)

    -- Reconciliation acknowledges deletion once and preserves authorization checks.
    t.test("lost delete response reconciles without incrementing the revision twice", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local id = create(f, 1)
        local revision = f.hub.previewDelete(OWNER, id).revision
        f.store.faults = { "after", "before", "before", "before", "before" }
        local receipt = f.hub.delete(OWNER, revision, id)
        expect.equal(receipt.status(), "PENDING")
        expect.falsy(f.hub.list(OWNER))
        f.advance(30)
        expect.equal(receipt.retry(), "CONFIRMED")
        expect.equal(f.hub.list(OWNER).slots[1].state, "AVAILABLE")
        expect.equal(f.hub.list(OWNER).revision, revision + 1)
    end)

    -- The receipt acknowledges an exact committed deletion even if its lease expired in transit.
    t.test("late delete confirmation acknowledges the commit without reviving the session", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        setLevel(f, create(f, 1), 25)
        local id = create(f, 2)
        local revision = f.hub.previewDelete(OWNER, id).revision
        f.store.after = function()
            f.advance(181)
        end

        local receipt = f.hub.delete(OWNER, revision, id)
        expect.equal(receipt.status(), "CONFIRMED")
        expect.equal(f.session.getState(OWNER), "LOCK_LOST")
        expect.falsy(f.hub.list(OWNER))
        expect.falsy(f.session.save(OWNER))
        expect.equal(f.store.data[KEY].revision, revision + 1)
        expect.equal(f.store.data[KEY].payload.characters[id], nil)
        local calls = f.store.calls
        expect.equal(receipt.retry(), "CONFIRMED")
        expect.equal(f.store.calls, calls)

        local newSession, newHub = f.server("synthetic-server-b")
        expect.truthy(newSession.open(OWNER))
        expect.equal(newHub.list(OWNER).slots[2].state, "AVAILABLE")
    end)

    -- Replay can acknowledge a committed delete after expiry without rewriting the record.
    t.test("lost delete response reconciles after lease expiry without another write", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        setLevel(f, create(f, 1), 25)
        local id = create(f, 2)
        local revision = f.hub.previewDelete(OWNER, id).revision
        f.store.faults = { "after", "before", "before", "before", "before" }

        local receipt = f.hub.delete(OWNER, revision, id)
        expect.equal(receipt.status(), "PENDING")
        local committed = f.store.data[KEY]
        expect.equal(committed.revision, revision + 1)
        expect.equal(committed.payload.characters[id], nil)
        local calls, writes = f.store.calls, f.store.writes
        f.advance(181)

        expect.equal(receipt.retry(), "CONFIRMED")
        expect.equal(f.store.calls, calls + 1)
        expect.equal(f.store.writes, writes)
        expect.equal(f.store.data[KEY], committed)
        expect.equal(f.session.getState(OWNER), "LOCK_LOST")
        expect.falsy(f.hub.list(OWNER))
        expect.falsy(f.session.save(OWNER))

        local newSession, newHub = f.server("synthetic-server-b")
        expect.truthy(newSession.open(OWNER))
        expect.equal(newHub.list(OWNER).slots[2].state, "AVAILABLE")
    end)

    -- A newer lease can replace the marker without revealing the fate of the old delete.
    t.test("lease takeover leaves a lost delete receipt indeterminate", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        setLevel(f, create(f, 1), 25)
        local id = create(f, 2)
        local revision = f.hub.previewDelete(OWNER, id).revision
        f.store.faults = { "after", "before", "before", "before", "before" }

        local receipt = f.hub.delete(OWNER, revision, id)
        expect.equal(receipt.status(), "PENDING")
        expect.equal(f.store.data[KEY].payload.characters[id], nil)
        f.advance(181)

        local newSession, newHub = f.server("synthetic-server-b")
        expect.truthy(newSession.open(OWNER))
        local newerRecord = f.store.data[KEY]
        expect.equal(newerRecord.revision, revision + 2)
        local calls, writes = f.store.calls, f.store.writes

        local state, reason = receipt.retry()
        expect.equal(state, "INDETERMINATE")
        expect.equal(reason, "OUTCOME_INDETERMINATE")
        expect.equal(f.store.calls, calls + 1)
        expect.equal(f.store.writes, writes)
        expect.equal(f.store.data[KEY], newerRecord)
        expect.equal(receipt.retry(), "INDETERMINATE")
        expect.equal(f.store.calls, calls + 1)
        expect.equal(f.session.getState(OWNER), "LOCK_LOST")
        expect.falsy(f.hub.list(OWNER))
        expect.equal(newHub.list(OWNER).slots[2].state, "AVAILABLE")
    end)

    -- A different server can take over an expired lease without receiving the old candidate.
    t.test("expired session cannot commit a deferred critical change", function()
        local f = fixture()
        expect.truthy(f.session.open(OWNER))
        local revision = f.hub.list(OWNER).revision
        f.store.budget = false
        local receipt = f.hub.create(OWNER, revision, 1, CLASS, "Feminine")
        expect.equal(receipt.status(), "PENDING")
        f.advance(181)
        f.store.budget = true
        local newSession, newHub = f.server("synthetic-server-b")
        expect.truthy(newSession.open(OWNER))
        local state, reason = receipt.retry()
        expect.equal(state, "REJECTED")
        expect.equal(reason, "LOCK_LOST")
        expect.equal(newHub.list(OWNER).slots[1].state, "AVAILABLE")
    end)
end
