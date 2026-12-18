--!strict
-- Isolated, server-side foundation. Dependencies (store, clock, IDs, budget and wait)
-- are explicitly injected. Nothing in this module starts live persistence or gameplay.
local SessionService = {}

local function validId(value: any): boolean
    return type(value) == "string" and #value > 0
end

function SessionService.new(adapter: any, envelope: any, options: any)
    assert(type(adapter.update) == "function", "Adapter required")
    assert(type(options.clock) == "function" and type(options.newId) == "function"
        and type(options.wait) == "function" and validId(options.jobId), "Dependencies required")
    local clock, newId, wait = options.clock, options.newId, options.wait
    local budget = options.canRequest or function() return true end
    local random = options.random or math.random
    local jobId = options.jobId
    local interval = options.interval or 60
    local jitter = options.jitter or 10
    local lease = options.lease or 180
    local margin = options.margin or 30
    local attempts = options.attempts or 5
    local recoveryDelay = options.recoveryDelay or 30
    assert(interval > 0 and jitter >= 0 and jitter < interval and margin > 0
        and lease > interval + jitter + margin and attempts >= 1 and attempts <= 5
        and attempts % 1 == 0 and recoveryDelay >= 1, "Invalid session policy")
    local handles: { [number]: any } = {}
    local service = {}
    local shutdownDeadline: number? = nil

    local function now(): number
        local value = clock()
        assert(type(value) == "number" and value >= 0 and value < 9007199254740991
            and value % 1 == 0, "Invalid server clock")
        return value
    end

    local function id(): string
        local value = newId()
        assert(validId(value), "Invalid generated ID")
        return value
    end

    local function rand(): number
        local value = random()
        assert(type(value) == "number" and value >= 0 and value <= 1, "Invalid random source")
        return value
    end

    local function makeOperation(handle: any, kind: string): any
        local issued = now()
        local op = {
            kind = kind,
            id = id(),
            issuedAt = issued,
            expiresAt = issued + lease,
            expectedRevision = if handle.record then handle.record.revision else nil,
            expectedEpoch = if handle.record then handle.record.session.lockEpoch else nil,
            snapshot = if handle.payload then envelope.checkedPayload(handle.payload, handle.owner) else nil,
        }
        if kind ~= "ACQUIRE" then assert(op.snapshot ~= nil, "Invalid staged payload") end
        return op
    end

    local function matchesSession(record: any, handle: any, epoch: number?): boolean
        local session = record.session
        return session.sessionToken == handle.token and session.jobId == jobId
            and (epoch == nil or session.lockEpoch == epoch)
    end

    local function owns(record: any, handle: any, epoch: number?, at: number): boolean
        local expiresAt = record.session.expiresAt
        return matchesSession(record, handle, epoch) and expiresAt ~= nil and expiresAt > at
    end

    local function transform(handle: any, op: any, raw: any, previousOutcomeUnknown: boolean?): (any?, string?, any?)
        -- Time is sampled again for safety if UpdateAsync's callback is delayed/replayed.
        -- Generated IDs, update timestamp, expiry target and snapshot are fixed per operation.
        local at = now()
        local current, reason
        if raw ~= nil then
            current, reason = envelope.checkedCopy(raw, handle.owner)
            if current == nil then return nil, reason end
        end

        -- Unknown-outcome replay: returning the already committed value does not
        -- increment revision, change balances, reapply mutations or extend the lease.
        if current and current.lastOperationId == op.id then
            if op.kind == "ACQUIRE" then
                if owns(current, handle, nil, at) then return current, nil end
            elseif current.revision == op.expectedRevision + 1 and current.session.lockEpoch == op.expectedEpoch then
                if op.kind == "CLOSE" and current.session.sessionToken == nil then return current, nil end
                -- An exact critical write is already committed. Cancel the update and
                -- return the observed record as proof, even if the lease has expired.
                if op.receipt and matchesSession(current, handle, op.expectedEpoch) then
                    return nil, nil, current
                end
                if op.kind ~= "CLOSE" and owns(current, handle, op.expectedEpoch, at) then return current, nil end
            end
            return nil, "LOCK_LOST"
        end

        local nextRecord
        if op.kind == "ACQUIRE" then
            if at >= op.expiresAt then return nil, "OP_EXPIRED" end
            if current and current.session.expiresAt ~= nil and current.session.expiresAt > at then
                return nil, "LOCKED"
            end
            nextRecord = current or {
                schemaVersion = 1, revision = 0, updatedAt = 0,
                session = { lockEpoch = 0 }, payload = envelope.newPayload(handle.owner),
            }
            nextRecord.session = {
                lockEpoch = nextRecord.session.lockEpoch + 1, jobId = jobId,
                sessionToken = handle.token, expiresAt = op.expiresAt,
            }
        else
            -- Missing/corrupt data or a mismatched/expired lease cannot be repaired
            -- by overwriting it with a cached or default payload.
            if not current or not owns(current, handle, op.expectedEpoch, at) then
                -- A later lease can replace the operation marker. If more than the
                -- acquisition was recorded, the earlier ambiguous write may have committed.
                if current and op.receipt and previousOutcomeUnknown
                    and current.session.lockEpoch > op.expectedEpoch
                    and current.revision > op.expectedRevision + 1 then
                    return nil, "OUTCOME_INDETERMINATE"
                end
                return nil, "LOCK_LOST"
            end
            if current.revision ~= op.expectedRevision then return nil, "REVISION_CONFLICT" end
            nextRecord = current
            nextRecord.payload = op.snapshot
            if op.kind == "CLOSE" then
                nextRecord.session = { lockEpoch = op.expectedEpoch } -- keep fencing epoch across release
            else
                if at >= op.expiresAt then return nil, "OP_EXPIRED" end
                nextRecord.session.expiresAt = math.max(current.session.expiresAt, op.expiresAt)
            end
        end

        nextRecord.revision += 1
        nextRecord.updatedAt = math.max(nextRecord.updatedAt, op.issuedAt)
        nextRecord.lastOperationId = op.id
        local valid, why = envelope.validate(nextRecord, handle.owner)
        if not valid then return nil, why end
        return nextRecord, nil
    end

    local function fail(handle: any, reason: string): (boolean, string)
        local receipt = if handle.pending then handle.pending.receipt else nil
        local indeterminate = reason == "OUTCOME_INDETERMINATE"
        if receipt then
            receipt.state = if indeterminate then "INDETERMINATE" else "REJECTED"
            receipt.reason = reason
        end
        handle.pending = nil
        handle.lastError = reason
        if indeterminate or reason == "LOCK_LOST" or reason == "REVISION_CONFLICT" or reason == "OP_EXPIRED" then
            handle.state = "LOCK_LOST"
        else
            handle.state = "FAILED"
        end
        return false, reason
    end

    local function schedule(handle: any, initial: boolean)
        local delay = if initial then math.floor(rand() * interval)
            else interval + math.floor((rand() * 2 - 1) * jitter)
        handle.nextDue = now() + delay
    end

    local function confirm(handle: any, op: any, result: any): (boolean, string?)
        local record, reason = envelope.checkedCopy(result, handle.owner)
        if not record then return fail(handle, reason or "INVALID_RESPONSE") end
        if record.lastOperationId ~= op.id then return fail(handle, "INVALID_RESPONSE") end
        if op.kind ~= "ACQUIRE" and (record.revision ~= op.expectedRevision + 1
            or record.session.lockEpoch ~= op.expectedEpoch) then
            return fail(handle, "INVALID_RESPONSE")
        end
        if op.kind == "CLOSE" then
            if record.session.sessionToken ~= nil then return fail(handle, "INVALID_RESPONSE") end
            handle.record = nil
            handle.payload = nil
            handle.dirty = false
            handle.pending = nil
            handle.lastError = nil
            handle.retryNotBefore = nil
            handle.state = "CLOSED"
            return true, nil
        end
        local expiresAt = record.session.expiresAt
        if not matchesSession(record, handle, op.expectedEpoch) or expiresAt == nil then
            return fail(handle, "LOCK_LOST")
        end
        local remaining = expiresAt - now()
        if remaining <= 0 and not op.receipt then return fail(handle, "LOCK_LOST") end
        handle.record = record
        handle.payload = envelope.checkedPayload(record.payload, handle.owner)
        if op.receipt then op.receipt.state = "CONFIRMED" end
        handle.dirty = false
        handle.pending = nil
        handle.lastError = nil
        handle.retryNotBefore = nil
        -- The committed write can be acknowledged after expiry without authorizing the session.
        if remaining <= 0 then
            handle.state = "LOCK_LOST"
            return true, nil
        end
        -- An acquisition or renewal too near expiry must not authorize gameplay.
        handle.state = if remaining <= margin then "DEGRADED" else "READY"
        if handle.closing then handle.state = "CLOSING" end
        schedule(handle, op.kind == "ACQUIRE")
        return true, nil
    end

    local function execute(handle: any): (boolean, string?)
        if handle.busy then return false, "BUSY" end
        if handle.retryNotBefore and now() < handle.retryNotBefore then return false, "RETRY_DEFERRED" end
        local op = handle.pending
        assert(op ~= nil, "Missing operation")
        handle.busy = true
        handle.state = if op.kind == "ACQUIRE" then "LOADING" elseif handle.closing then "CLOSING" else "SAVING"
        local success, result, reason = pcall(function()
            for attempt = 1, attempts do
                if shutdownDeadline ~= nil and now() >= shutdownDeadline then return false, "SHUTDOWN_DEADLINE" end
                if not budget() then return false, "BUDGET_DEFERRED" end
                if op.kind == "ACQUIRE" and now() >= op.expiresAt then
                    return fail(handle, "OP_EXPIRED")
                end
                local previousOutcomeUnknown = op.outcomeUnknown
                -- A thrown adapter call can also leave a committed write unconfirmed.
                op.outcomeUnknown = true
                local response = adapter.update(handle.key, function(raw: any)
                    return transform(handle, op, raw, previousOutcomeUnknown)
                end)
                if response.status == "CONFIRMED" then return confirm(handle, op, response.value) end
                if response.status == "CANCELLED" then
                    -- A rejection before the callback only settles this attempt.
                    if previousOutcomeUnknown and response.reason == "DEFINITIVE_ERROR" then
                        return false, "UNKNOWN_OPERATION"
                    end
                    return fail(handle, response.reason)
                end
                if response.status ~= "UNKNOWN" then return fail(handle, "INVALID_ADAPTER_RESPONSE") end
                if attempt < attempts then
                    local base = 2 ^ (attempt - 1)
                    local delay = base * (1 + rand() * 0.25)
                    if shutdownDeadline ~= nil and now() + delay >= shutdownDeadline then
                        return false, "SHUTDOWN_DEADLINE"
                    end
                    wait(delay)
                end
            end
            -- Keep the exact operation for reconciliation on a later cycle.
            return false, "RETRY_EXHAUSTED"
        end)
        handle.busy = false
        if not success then
            -- Unexpected adapter/dependency error may hide a committed write.
            handle.lastError = "UNKNOWN_OPERATION"
            if handle.pending then handle.retryNotBefore = now() + recoveryDelay end
            handle.state = if handle.closing then "CLOSING" else "DEGRADED"
            return false, "UNKNOWN_OPERATION"
        end
        if not result and handle.pending ~= nil then
            handle.lastError = reason
            handle.retryNotBefore = now() + recoveryDelay
            handle.state = if handle.closing then "CLOSING" elseif op.kind == "ACQUIRE" then "LOADING" else "DEGRADED"
        end
        return result, reason
    end

    local function canStage(handle: any): boolean
        if shutdownDeadline ~= nil then return false end
        if handle.busy or handle.pending ~= nil or handle.closing or handle.record == nil then return false end
        if handle.state ~= "READY" and handle.state ~= "SAVE_PENDING" then return false end
        local remaining = handle.record.session.expiresAt - now()
        if remaining <= 0 then handle.state = "LOCK_LOST"; return false end
        if remaining <= margin then handle.state = "DEGRADED"; return false end
        return true
    end

    function service.open(owner: number): (boolean, string?)
        if shutdownDeadline ~= nil then return false, "SHUTTING_DOWN" end
        if not envelope.isOwnerId(owner) then return false, "INVALID_OWNER" end
        local handle = handles[owner]
        if handle then
            if handle.busy then return false, "BUSY" end
            if handle.pending and handle.pending.kind == "ACQUIRE" and not handle.closing then return execute(handle) end
            if handle.state ~= "CLOSED" and not (handle.record == nil and handle.pending == nil
                and (handle.state == "FAILED" or handle.state == "LOCK_LOST")) then
                return false, "SESSION_EXISTS"
            end
        end
        handle = { owner = owner, key = "u:" .. string.format("%.0f", owner), token = id(),
            state = "LOADING", dirty = false, busy = false, closing = false }
        handles[owner] = handle
        handle.pending = makeOperation(handle, "ACQUIRE")
        return execute(handle)
    end

    function service.getState(owner: number): string
        local handle = handles[owner]
        if not handle then return "NOT_LOADED" end
        if handle.record and not handle.pending and not handle.busy and not handle.closing then
            if handle.record.session.expiresAt <= now() and handle.state ~= "FAILED" then
                handle.state = "LOCK_LOST"
            elseif handle.record.session.expiresAt - now() <= margin
                and (handle.state == "READY" or handle.state == "SAVE_PENDING") then
                handle.state = "DEGRADED"
            end
        end
        return handle.state
    end

    -- Server-only defensive copy of last confirmed envelope, never a client payload.
    function service.getSnapshot(owner: number): any?
        local handle = handles[owner]
        if not handle or not canStage(handle) then return nil end
        return envelope.checkedCopy(handle.record, owner)
    end

    local function checkedCandidate(handle: any, payload: any): (any?, string?)
        local copy, reason = envelope.checkedPayload(payload, handle.owner)
        if not copy then return nil, reason end
        -- Include envelope overhead when validating a replacement payload.
        local candidate = envelope.checkedCopy(handle.record, handle.owner)
        candidate.payload = copy
        local valid, why = envelope.validate(candidate, handle.owner)
        if not valid then return nil, why end
        return copy, nil
    end

    function service.stagePayload(owner: number, payload: any): (boolean, string?)
        local handle = handles[owner]
        if not handle or not canStage(handle) then return false, "NOT_READY" end
        local copy, reason = checkedCandidate(handle, payload)
        if not copy then return false, reason end
        handle.payload = copy
        handle.dirty = true
        handle.state = "SAVE_PENDING"
        return true, nil
    end

    -- Critical mutations have a private candidate and a receipt tied to one write.
    -- Autosave and close can reconcile the same pending write through the normal path.
    function service.commitPayload(owner: number, expectedRevision: number, payload: any): (any?, string?)
        local handle = handles[owner]
        if not handle or not canStage(handle) or handle.dirty then return nil, "NOT_READY" end
        if handle.record.revision ~= expectedRevision then return nil, "REVISION_CONFLICT" end
        local copy, reason = checkedCandidate(handle, payload)
        if not copy then return nil, reason end

        local operation = makeOperation(handle, "SAVE")
        operation.snapshot = copy
        local outcome: { state: string, reason: string? } = { state = "PENDING" }
        operation.receipt = outcome
        handle.pending = operation

        local function status(): (string, string?)
            if outcome.state == "PENDING" then return outcome.state, handle.lastError end
            return outcome.state, outcome.reason
        end

        local function retry(): (string, string?)
            if handle.pending == operation and shutdownDeadline == nil then execute(handle) end
            return status()
        end

        execute(handle)
        return table.freeze({ status = status, retry = retry }), nil
    end

    function service.save(owner: number): (boolean, string?)
        if shutdownDeadline ~= nil then return false, "SHUTTING_DOWN" end
        local handle = handles[owner]
        if not handle or handle.busy or handle.closing then return false, "NOT_READY" end
        if handle.pending then
            if handle.pending.kind ~= "SAVE" then return false, "NOT_READY" end
            return execute(handle)
        end
        if not handle.record or not (handle.state == "READY" or handle.state == "SAVE_PENDING"
            or handle.state == "DEGRADED") then return false, "NOT_READY" end
        if handle.record.session.expiresAt <= now() then return fail(handle, "LOCK_LOST") end
        handle.pending = makeOperation(handle, "SAVE") -- renew even when clean
        return execute(handle)
    end

    function service.tick(owner: number): (boolean, string?)
        if shutdownDeadline ~= nil then return false, "SHUTTING_DOWN" end
        local handle = handles[owner]
        if not handle or handle.busy or handle.closing or not handle.record then return false, "NOT_READY" end
        if handle.pending or now() >= handle.nextDue
            or handle.record.session.expiresAt - now() <= margin then return service.save(owner) end
        return true, "NOT_DUE"
    end

    function service.close(owner: number): (boolean, string?)
        local handle = handles[owner]
        if not handle then return false, "NOT_LOADED" end
        if handle.state == "CLOSED" then return true, nil end
        if shutdownDeadline ~= nil and now() >= shutdownDeadline then return false, "SHUTDOWN_DEADLINE" end
        if handle.busy then return false, "BUSY" end
        if not handle.record or handle.state == "FAILED" or handle.state == "LOCK_LOST" then return false, "NOT_READY" end
        handle.closing = true
        if handle.pending then
            local isClose = handle.pending.kind == "CLOSE"
            local ok, reason = execute(handle)
            if isClose or not ok then return ok, reason end
        end
        if handle.record.session.expiresAt <= now() then return fail(handle, "LOCK_LOST") end
        handle.pending = makeOperation(handle, "CLOSE")
        return execute(handle)
    end

    -- Isolated shutdown gate, not a live BindToClose hook. Calling close per account
    -- remains the responsibility of later orchestration. An in-flight request cannot
    -- be cancelled by this deadline; no new retry is launched past it.
    function service.beginShutdown(): number
        if shutdownDeadline == nil then
            shutdownDeadline = now() + 25
            for _, handle in pairs(handles) do
                if handle.state ~= "CLOSED" then
                    handle.closing = true
                    if not handle.busy and handle.record and handle.state ~= "LOCK_LOST"
                        and handle.state ~= "FAILED" then handle.state = "CLOSING" end
                end
            end
        end
        return shutdownDeadline :: number
    end

    return table.freeze(service)
end

return table.freeze(SessionService)
