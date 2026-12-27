-- Metadata-only PCSX-Redux trace helper for the supported USA disc.
-- Run with: -interpreter -debugger -gdb -dofile /absolute/path/fm_trace.lua
-- Set FM_TRACE_OUTPUT before loading to choose a private output path.

FMTrace = FMTrace or {}
FMTrace.output_path = FM_TRACE_OUTPUT or "user-data/traces/fm-trace.jsonl"
FMTrace.sequence = 0
FMTrace.breakpoints = {}
FMTrace.listeners = {}

local function escape_json(value)
    return tostring(value):gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n")
end

local function hex32(value)
    return string.format("0x%08x", tonumber(value) or 0)
end

local function emit(kind, fields)
    FMTrace.sequence = FMTrace.sequence + 1
    local parts = {
        string.format('"sequence":%d', FMTrace.sequence),
        string.format('"kind":"%s"', escape_json(kind))
    }
    for key, value in pairs(fields or {}) do
        if type(value) == "number" then
            table.insert(parts, string.format('"%s":%d', escape_json(key), value))
        elseif type(value) == "boolean" then
            table.insert(parts, string.format('"%s":%s', escape_json(key), tostring(value)))
        else
            table.insert(parts, string.format('"%s":"%s"', escape_json(key), escape_json(value)))
        end
    end
    local handle, message = io.open(FMTrace.output_path, "a")
    if not handle then
        print("FMTrace: cannot open output: " .. tostring(message))
        return
    end
    handle:write("{" .. table.concat(parts, ",") .. "}\n")
    handle:close()
end

function FMTrace.watch_write(label, address, width)
    local bp = PCSX.addBreakpoint(address, "Write", width, label, function(hit_address, hit_width, cause)
        local ok, message = pcall(function()
            local registers = PCSX.getRegisters()
            emit("ram_write", {
                label = label,
                address = tonumber(hit_address),
                width = tonumber(hit_width),
                pc = tonumber(registers.pc),
                pc_hex = hex32(registers.pc),
                cause = cause
            })
        end)
        if not ok then print("FMTrace write callback: " .. tostring(message)) end
    end)
    table.insert(FMTrace.breakpoints, bp)
    return bp
end

function FMTrace.watch_exec(label, address)
    local bp = PCSX.addBreakpoint(address, "Exec", 4, label, function(hit_address)
        local ok, message = pcall(function()
            local registers = PCSX.getRegisters()
            emit("exec", {
                label = label,
                address = tonumber(hit_address),
                pc = tonumber(registers.pc),
                pc_hex = hex32(registers.pc)
            })
        end)
        if not ok then print("FMTrace exec callback: " .. tostring(message)) end
    end)
    table.insert(FMTrace.breakpoints, bp)
    return bp
end

function FMTrace.checkpoint(label)
    local registers = PCSX.getRegisters()
    emit("checkpoint", { label = label, pc = tonumber(registers.pc), pc_hex = hex32(registers.pc) })
end

table.insert(FMTrace.listeners, PCSX.Events.createEventListener("ExecutionFlow::Reset", function(event)
    emit("checkpoint", { label = "emulator_reset", hard = event.hard })
end))

table.insert(FMTrace.listeners, PCSX.Events.createEventListener("IsoMounted", function()
    emit("checkpoint", { label = "iso_mounted" })
end))

table.insert(FMTrace.listeners, PCSX.Events.createEventListener("Quitting", function()
    emit("checkpoint", { label = "emulator_quit" })
end))

emit("checkpoint", {
    label = "trace_helper_loaded",
    disc_sha256 = "6e22494a45bf50fa2d239cd3819a57163a5f9b91e0365babc3e101509b5c3a7c"
})
print("FMTrace loaded. Add narrow watches with FMTrace.watch_exec or FMTrace.watch_write.")
