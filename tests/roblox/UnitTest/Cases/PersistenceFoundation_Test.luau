-- All identifiers and records below are synthetic. Never obtains DataStoreService.
return function(t)
    local expect = t.expect
    local Envelope = t.modules.PersistenceEnvelope
    local Adapter = t.modules.PersistenceUpdateAdapter
    local Session = t.modules.PersistenceSessionService
    local OWNER = 900000000001
    local KEY = "u:900000000001"

    local function clone(value)
        if type(value) ~= "table" then return value end
        local result = {}
        for k, v in pairs(value) do result[k] = clone(v) end
        return result
    end

    local function fixture(config)
        config = config or {}
        local env = Envelope.new(config.envelope or {
            -- Artificial test schema, not a character catalog or gameplay contract.
            characterPolicy = function(_, character)
                return type(character.marker) == "number"
            end,
        })
        local clock = { at = 1000 }
        local nextId = 0
        local store = { data = {}, failures = {}, calls = 0, commits = 0, waits = {}, budget = true }
        function store:UpdateAsync(key, callback)
            self.calls += 1
            local mode = table.remove(self.failures, 1)
            if mode == "before" then error("synthetic failure before write") end
            if mode == "definitive" then error("synthetic definitive rejection") end
            if self.before then
                local hook = self.before
                self.before = nil
                hook()
            end
            local nextValue, userIds, metadata = callback(clone(self.data[key]), self.keyInfo)
            if mode == "repeat" then
                -- Simulate another callback evaluation on the same current value.
                nextValue, userIds, metadata = callback(clone(self.data[key]), self.keyInfo)
            end
            if nextValue ~= nil then
                self.data[key] = clone(nextValue)
                self.userIds, self.metadata = userIds, metadata
                self.commits += 1
            end
            if self.after then
                local hook = self.after
                self.after = nil
                hook()
            end
            if mode == "after" then error("synthetic lost response after write") end
            return clone(nextValue)
        end
        local function server(job)
            return Session.new(Adapter.new(store, function(err)
                return string.find(tostring(err), "synthetic definitive rejection", 1, true) ~= nil
            end), env, {
                clock = function() return clock.at end,
                newId = function()
                    nextId += 1
                    return "synthetic-id-" .. tostring(nextId)
                end,
                jobId = job,
                wait = function(seconds)
                    table.insert(store.waits, seconds)
                    clock.at += math.ceil(seconds)
                end,
                random = function() return 0.5 end,
                canRequest = function() return store.budget end,
            })
        end
        return { env = env, store = store, clock = clock, a = server("fake-job-a"), server = server }
    end

    local function assertResult(ok, reason, expectedReason)
        expect.falsy(ok)
        expect.equal(reason, expectedReason)
    end

    local function testPayload(marker)
        return { ownerUserId = OWNER, characters = {
            ["synthetic-character"] = { slotIndex = 1, marker = marker },
        } }
    end

    t.test("new account is created only via a successful atomic acquisition", function()
        local f = fixture()
        expect.equal(f.a.getState(OWNER), "NOT_LOADED")
        expect.falsy(f.a.getSnapshot(OWNER))
        expect.truthy(f.a.open(OWNER))
        local record = f.a.getSnapshot(OWNER)
        expect.equal(record.schemaVersion, 1)
        expect.equal(record.revision, 1)
        expect.equal(record.session.lockEpoch, 1)
        expect.equal(record.session.expiresAt, 1180)
        expect.equal(record.payload.ownerUserId, OWNER)
        expect.equal(next(record.payload.characters), nil)
        expect.equal(f.a.getState(OWNER), "READY")
        expect.equal(f.store.commits, 1)
    end)

    t.test("invalid owner does not reach adapter", function()
        local f = fixture()
        for _, owner in ipairs({ 0, -1, 1.5, "arbitrary-key" }) do
            local ok, reason = f.a.open(owner)
            assertResult(ok, reason, "INVALID_OWNER")
        end
        expect.equal(f.store.calls, 0)
    end)

    t.test("default policy rejects nonempty characters without an approved schema", function()
        local f = fixture({ envelope = {} })
        expect.truthy(f.a.open(OWNER))
        local ok, reason = f.a.stagePayload(OWNER, testPayload(1))
        assertResult(ok, reason, "UNSUPPORTED_CHARACTER_SCHEMA")
        expect.equal(f.store.commits, 1)
    end)

    t.test("buffering is isolated; confirmed save updates revision and reload preserves data", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        local candidate = testPayload(7)
        expect.truthy(f.a.stagePayload(OWNER, candidate))
        candidate.characters["synthetic-character"].marker = 999
        expect.equal(f.a.getState(OWNER), "SAVE_PENDING")
        expect.equal(next(f.store.data[KEY].payload.characters), nil)
        expect.truthy(f.a.save(OWNER))
        local snapshot = f.a.getSnapshot(OWNER)
        expect.equal(snapshot.revision, 2)
        expect.equal(snapshot.payload.characters["synthetic-character"].marker, 7)
        snapshot.payload.characters["synthetic-character"].marker = 123
        expect.equal(f.a.getSnapshot(OWNER).payload.characters["synthetic-character"].marker, 7)
        expect.truthy(f.a.close(OWNER))
        local b = f.server("fake-job-b")
        expect.truthy(b.open(OWNER))
        expect.equal(b.getSnapshot(OWNER).payload.characters["synthetic-character"].marker, 7)
        expect.equal(b.getSnapshot(OWNER).session.lockEpoch, 2)
        expect.equal(b.getSnapshot(OWNER).revision, 4)
    end)

    t.test("clean periodic renewal is staggered and preserves data", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        f.clock.at = 1029
        local ok, reason = f.a.tick(OWNER)
        expect.truthy(ok)
        expect.equal(reason, "NOT_DUE")
        expect.equal(f.store.commits, 1)
        f.clock.at = 1030
        expect.truthy(f.a.tick(OWNER))
        expect.equal(f.store.data[KEY].revision, 2)
        expect.equal(f.store.data[KEY].session.expiresAt, 1210)
        expect.equal(next(f.store.data[KEY].payload.characters), nil)
        f.clock.at = 1089
        ok, reason = f.a.tick(OWNER)
        expect.truthy(ok)
        expect.equal(reason, "NOT_DUE")
        f.clock.at = 1090
        expect.truthy(f.a.tick(OWNER))
        expect.equal(f.store.data[KEY].revision, 3)
    end)

    t.test("another active session is refused; release retains epoch and allows reacquisition", function()
        local f = fixture()
        local b = f.server("fake-job-b")
        expect.truthy(f.a.open(OWNER))
        local ok, reason = b.open(OWNER)
        assertResult(ok, reason, "LOCKED")
        expect.equal(f.store.commits, 1)
        expect.truthy(f.a.close(OWNER))
        expect.equal(f.store.data[KEY].session.sessionToken, nil)
        expect.equal(f.store.data[KEY].session.lockEpoch, 1)
        local calls = f.store.calls
        expect.truthy(f.a.close(OWNER))
        expect.equal(f.store.calls, calls)
        expect.truthy(b.open(OWNER))
        expect.equal(b.getSnapshot(OWNER).session.lockEpoch, 2)
    end)

    t.test("parallel request for same local account is refused", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        local observed = {}
        f.store.before = function()
            observed.open = { f.a.open(OWNER) }
            observed.stage = { f.a.stagePayload(OWNER, testPayload(1)) }
            observed.close = { f.a.close(OWNER) }
        end
        expect.truthy(f.a.save(OWNER))
        assertResult(observed.open[1], observed.open[2], "BUSY")
        assertResult(observed.stage[1], observed.stage[2], "NOT_READY")
        assertResult(observed.close[1], observed.close[2], "BUSY")
        expect.equal(f.store.data[KEY].revision, 2)
    end)

    t.test("expired owner cannot overwrite newer epoch even inside delayed callback", function()
        local f = fixture()
        local b = f.server("fake-job-b")
        expect.truthy(f.a.open(OWNER))
        expect.truthy(f.a.stagePayload(OWNER, testPayload(15)))
        f.store.before = function()
            f.clock.at = 1181
            expect.truthy(b.open(OWNER))
        end
        local ok, reason = f.a.save(OWNER)
        assertResult(ok, reason, "LOCK_LOST")
        expect.equal(f.a.getState(OWNER), "LOCK_LOST")
        expect.equal(f.store.data[KEY].session.lockEpoch, 2)
        expect.equal(next(f.store.data[KEY].payload.characters), nil)
        expect.falsy(f.a.getSnapshot(OWNER))
        expect.falsy(f.a.close(OWNER))
    end)

    t.test("response delayed beyond lease never authorizes ready", function()
        local f = fixture()
        f.store.after = function() f.clock.at = 1181 end
        local ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "LOCK_LOST")
        expect.falsy(f.a.getSnapshot(OWNER))
        expect.equal(f.store.data[KEY].revision, 1)
    end)

    t.test("near expiry suspends staging but allows valid renewal", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        f.clock.at = 1150
        expect.equal(f.a.getState(OWNER), "DEGRADED")
        local ok, reason = f.a.stagePayload(OWNER, testPayload(2))
        assertResult(ok, reason, "NOT_READY")
        expect.truthy(f.a.tick(OWNER))
        expect.equal(f.a.getState(OWNER), "READY")
        expect.equal(f.store.data[KEY].session.expiresAt, 1330)
    end)

    t.test("revision conflict rejects stale snapshot even when token matches", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        f.store.data[KEY].revision += 1
        local ok, reason = f.a.save(OWNER)
        assertResult(ok, reason, "REVISION_CONFLICT")
        expect.equal(f.store.data[KEY].revision, 2)
        expect.equal(f.store.commits, 1)
    end)

    t.test("unknown acquisition outcome is replayed without double revision", function()
        local f = fixture()
        f.store.failures = { "after" }
        expect.truthy(f.a.open(OWNER))
        expect.equal(f.store.calls, 2)
        expect.equal(f.store.data[KEY].revision, 1)
        expect.equal(f.store.data[KEY].session.lockEpoch, 1)
        expect.equal(f.a.getState(OWNER), "READY")
    end)

    -- A rejection of a retry cannot resolve the outcome of the earlier write.
    t.test("definitive retry rejection preserves an unconfirmed acquisition", function()
        local f = fixture()
        f.store.failures = { "after", "definitive" }

        local ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "UNKNOWN_OPERATION")
        expect.equal(f.store.calls, 2)
        local committed = f.store.data[KEY]
        expect.falsy(f.a.getSnapshot(OWNER))
        ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "RETRY_DEFERRED")
        expect.equal(f.store.calls, 2)

        f.clock.at += 30
        expect.truthy(f.a.open(OWNER))
        local snapshot = f.a.getSnapshot(OWNER)
        expect.equal(f.store.calls, 3)
        expect.equal(f.a.getState(OWNER), "READY")
        expect.equal(snapshot.lastOperationId, committed.lastOperationId)
        expect.equal(snapshot.session.sessionToken, committed.session.sessionToken)
        expect.equal(snapshot.session.lockEpoch, 1)
        expect.equal(snapshot.revision, 1)
    end)

    t.test("replayed callback and unknown save do not repeat payload or revision", function()
        local f = fixture()
        f.store.failures = { "repeat" }
        expect.truthy(f.a.open(OWNER))
        expect.equal(f.store.data[KEY].revision, 1)
        expect.truthy(f.a.stagePayload(OWNER, testPayload(8)))
        f.store.failures = { "after" }
        expect.truthy(f.a.save(OWNER))
        expect.equal(f.store.data[KEY].revision, 2)
        expect.equal(f.store.data[KEY].payload.characters["synthetic-character"].marker, 8)
    end)

    t.test("unknown release replays once with no resurrection or extra revision", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        expect.truthy(f.a.stagePayload(OWNER, testPayload(9)))
        f.store.failures = { "after" }
        expect.truthy(f.a.close(OWNER))
        expect.equal(f.a.getState(OWNER), "CLOSED")
        expect.equal(f.store.data[KEY].revision, 2)
        expect.equal(f.store.data[KEY].session.sessionToken, nil)
        expect.equal(f.store.data[KEY].payload.characters["synthetic-character"].marker, 9)
    end)

    t.test("five failed reads/writes create no empty record and retries are deferred", function()
        local f = fixture()
        f.store.failures = { "before", "before", "before", "before", "before" }
        local ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "RETRY_EXHAUSTED")
        expect.equal(f.store.calls, 5)
        expect.equal(#f.store.waits, 4)
        expect.equal(f.store.data[KEY], nil)
        expect.equal(f.a.getState(OWNER), "LOADING")
        expect.falsy(f.a.stagePayload(OWNER, testPayload(3)))
        ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "RETRY_DEFERRED")
        expect.equal(f.store.calls, 5)
        f.clock.at += 30
        expect.truthy(f.a.open(OWNER))
        expect.equal(f.store.data[KEY].revision, 1)
    end)

    t.test("exhausted unknown write retained for reconciliation; close cannot bypass it", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        expect.truthy(f.a.stagePayload(OWNER, testPayload(42)))
        f.store.failures = { "after", "after", "after", "after", "after" }
        local ok, reason = f.a.save(OWNER)
        assertResult(ok, reason, "RETRY_EXHAUSTED")
        expect.equal(f.store.data[KEY].revision, 2)
        expect.equal(f.a.getState(OWNER), "DEGRADED")
        expect.falsy(f.a.stagePayload(OWNER, testPayload(7)))
        ok, reason = f.a.close(OWNER)
        assertResult(ok, reason, "RETRY_DEFERRED")
        f.clock.at += 30
        expect.truthy(f.a.close(OWNER))
        expect.equal(f.store.data[KEY].revision, 3)
        expect.equal(f.store.data[KEY].payload.characters["synthetic-character"].marker, 42)
        expect.equal(f.store.data[KEY].session.sessionToken, nil)
    end)

    t.test("budget deferral sends no storage calls", function()
        local f = fixture()
        f.store.budget = false
        local ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "BUDGET_DEFERRED")
        expect.equal(f.store.calls, 0)
        f.store.budget = true
        f.clock.at += 30
        expect.truthy(f.a.open(OWNER))
    end)

    t.test("definitive rejection is not retried", function()
        local f = fixture()
        f.store.failures = { "definitive" }
        local ok, reason = f.a.open(OWNER)
        assertResult(ok, reason, "DEFINITIVE_ERROR")
        expect.equal(f.store.calls, 1)
        expect.equal(f.store.data[KEY], nil)
    end)

    t.test("existing metadata and associated IDs are preserved by adapter", function()
        local f = fixture()
        f.store.keyInfo = {
            GetUserIds = function() return { OWNER } end,
            GetMetadata = function() return { fixture = "synthetic" } end,
        }
        expect.truthy(f.a.open(OWNER))
        expect.equal(f.store.userIds[1], OWNER)
        expect.equal(f.store.metadata.fixture, "synthetic")
        expect.truthy(f.a.save(OWNER))
        expect.equal(f.store.metadata.fixture, "synthetic")
    end)

    t.test("future schema, invalid session, bad owner and corruption are never replaced", function()
        for _, corrupt in ipairs({
            function(record) record.schemaVersion = 99; return record end,
            function(record) record.session = { lockEpoch = 1, jobId = "bad" }; return record end,
            function(record) record.payload.ownerUserId = OWNER + 1; return record end,
            function(_) return "broken" end,
            function(record) record.revision = -1; return record end,
        }) do
            local f = fixture()
            expect.truthy(f.a.open(OWNER))
            expect.truthy(f.a.close(OWNER))
            local raw = corrupt(f.store.data[KEY])
            f.store.data[KEY] = raw
            local commits = f.store.commits
            local b = f.server("fake-job-b")
            expect.falsy(b.open(OWNER))
            expect.equal(f.store.commits, commits)
            expect.equal(f.store.data[KEY], raw)
        end
    end)

    t.test("invalid slot index, duplicate slot and excessive characters are rejected", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        for _, entries in ipairs({
            { x = { slotIndex = 4, marker = 1 } },
            { x = { slotIndex = 1, marker = 1 }, y = { slotIndex = 1, marker = 2 } },
            { a = { slotIndex = 1, marker = 1 }, b = { slotIndex = 2, marker = 2 },
                c = { slotIndex = 3, marker = 3 }, d = { slotIndex = 3, marker = 4 } },
        }) do
            local ok, reason = f.a.stagePayload(OWNER, { ownerUserId = OWNER, characters = entries })
            assertResult(ok, reason, "INVALID_CHARACTER_INDEX")
        end
    end)

    t.test("non-serializable payload, cycles, mixed or sparse arrays and oversized strings rejected", function()
        local env = Envelope.new({ maxBytes = 1024, characterPolicy = function() return true end })
        local cyclic = {}; cyclic.self = cyclic
        for _, value in ipairs({
            cyclic, function() end, math.huge, 0/0,
            { [1] = "a", [3] = "b" }, { [1] = "a", key = "b" },
            string.rep("a", 2000),
        }) do
            local payload = { ownerUserId = OWNER, characters = { x = { slotIndex = 1, marker = value } } }
            expect.falsy(env.validatePayload(payload, OWNER))
        end
    end)

    t.test("depth and node bounds reject pathological trees", function()
        local depthEnv = Envelope.new({ maxDepth = 4, characterPolicy = function() return true end })
        local nodeEnv = Envelope.new({ maxNodes = 4, characterPolicy = function() return true end })
        local payload = { ownerUserId = OWNER, characters = { x = { slotIndex = 1, marker = { a = { b = true } } } } }
        expect.falsy(depthEnv.validatePayload(payload, OWNER))
        expect.falsy(nodeEnv.validatePayload(payload, OWNER))
    end)

    t.test("explicit synthetic migration is sequential and does not mutate input", function()
        local env = Envelope.new()
        local input = { schemaVersion = 1, legacy = "fixture" }
        local output = env.migrate(input, 3, {
            [1] = function(candidate) candidate.schemaVersion = 2; candidate.step = 1; return candidate end,
            [2] = function(candidate) candidate.schemaVersion = 3; candidate.step += 1; return candidate end,
        })
        expect.equal(output.schemaVersion, 3)
        expect.equal(output.step, 2)
        expect.equal(input.schemaVersion, 1)
        expect.equal(input.step, nil)
    end)

    t.test("migration failure and downgrade are fail-closed", function()
        local env = Envelope.new()
        local input = { schemaVersion = 1, original = true }
        local result, reason = env.migrate(input, 3, {
            [1] = function(candidate) candidate.schemaVersion = 2; candidate.original = false; return candidate end,
            [2] = function() error("synthetic migration failure") end,
        })
        expect.equal(result, nil)
        expect.equal(reason, "MIGRATION_FAILED")
        expect.equal(input.schemaVersion, 1)
        expect.truthy(input.original)
        result, reason = env.migrate(input, 0, {})
        expect.equal(result, nil)
        expect.equal(reason, "UNSUPPORTED_SCHEMA")
        result, reason = env.migrate(input, 2, {})
        expect.equal(result, nil)
        expect.equal(reason, "MISSING_MIGRATION")
    end)

    t.test("shutdown blocks new gameplay and allows final save and release before deadline", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        expect.truthy(f.a.stagePayload(OWNER, testPayload(11)))
        local deadline = f.a.beginShutdown()
        expect.equal(deadline, 1025)
        expect.equal(f.a.beginShutdown(), deadline)
        expect.equal(f.a.getState(OWNER), "CLOSING")
        local ok, reason = f.a.open(OWNER + 1)
        assertResult(ok, reason, "SHUTTING_DOWN")
        expect.falsy(f.a.stagePayload(OWNER, testPayload(2)))
        expect.truthy(f.a.close(OWNER))
        expect.equal(f.store.data[KEY].session.sessionToken, nil)
        expect.equal(f.store.data[KEY].payload.characters["synthetic-character"].marker, 11)
    end)

    t.test("shutdown deadline prevents new requests and does not force unlock", function()
        local f = fixture()
        expect.truthy(f.a.open(OWNER))
        f.a.beginShutdown()
        f.clock.at = 1025
        local calls = f.store.calls
        local ok, reason = f.a.close(OWNER)
        assertResult(ok, reason, "SHUTDOWN_DEADLINE")
        expect.equal(f.store.calls, calls)
        expect.truthy(f.store.data[KEY].session.sessionToken ~= nil)
    end)

    t.test("different fictitious owners remain isolated", function()
        local f = fixture()
        local other = OWNER + 1
        expect.truthy(f.a.open(OWNER))
        expect.truthy(f.a.open(other))
        expect.truthy(f.a.stagePayload(OWNER, testPayload(100)))
        expect.truthy(f.a.save(OWNER))
        expect.equal(next(f.a.getSnapshot(other).payload.characters), nil)
        expect.equal(f.a.getSnapshot(other).revision, 1)
    end)
end
