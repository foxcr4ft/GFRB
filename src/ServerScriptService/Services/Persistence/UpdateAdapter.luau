--!strict
-- An explicitly injected UpdateAsync-compatible object. This module never obtains
-- DataStoreService, selects a store, or calls it at startup. Tests inject a memory fake.
local UpdateAdapter = {}

function UpdateAdapter.new(store: any, classifyError: ((any) -> boolean)?)
    assert(store ~= nil and type(store.UpdateAsync) == "function", "UpdateAsync adapter required")
    local adapter = {}

    function adapter.update(key: string, transform: (any) -> (any?, string?, any?)): any
        local cancellation: string? = nil
        local observed: any? = nil
        local ok, result = pcall(function()
            return store:UpdateAsync(key, function(current: any, keyInfo: any)
                local nextValue, reason, confirmedRecord = transform(current)
                -- The transform can be replayed by the implementation. Only the last
                -- callback outcome is relevant; no external side effects in transform.
                cancellation = reason
                observed = if nextValue == nil then confirmedRecord else nil
                if nextValue == nil then return nil end
                -- Preserve existing metadata and associated IDs if supplied by the store.
                -- Do not invent metadata or expose identifiers in logs.
                if keyInfo ~= nil then
                    return nextValue, keyInfo:GetUserIds(), keyInfo:GetMetadata()
                end
                return nextValue
            end)
        end)
        if not ok then
            -- Only a trusted classifier may mark an error as definitively non-committed.
            if classifyError ~= nil then
                local classified, definitive = pcall(classifyError, result)
                if classified and definitive == true then
                    return { status = "CANCELLED", reason = "DEFINITIVE_ERROR" }
                end
            end
            -- A thrown call may have committed. Do not expose raw errors or profile data.
            return { status = "UNKNOWN", reason = "REQUEST_FAILED" }
        end
        if result == nil then
            -- The callback can prove a previous commit while cancelling this write.
            if observed ~= nil then return { status = "CONFIRMED", value = observed } end
            return { status = "CANCELLED", reason = cancellation or "CANCELLED" }
        end
        return { status = "CONFIRMED", value = result }
    end

    return table.freeze(adapter)
end

return table.freeze(UpdateAdapter)
