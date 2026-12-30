-- PRInbox for OmniWM, the data half: `require("./prinbox")` from ~/.config/omniwm/init.luau (docs/omniwm.md).
-- Written by `prinbox install omniwm`, which replaces it on the next run, so edits here are lost.
-- Runs the prinbox command on a timer and publishes its JSON as shell variables, which the prinbox widget draws.
-- Kept to the syntax Luau shares with LuaJIT, so Tests/Adapters/omniwm/run.lua can load it.

local EVERY_SECONDS = 30
-- The app refreshes the shared cache every 5 minutes. The margin covers the refresh itself, so while the app runs these
-- calls are served from the cache.
local MAX_AGE_SECONDS = 420
-- A failed fetch does not renew the cache, so without a pause every tick would ask GitHub again. The rate limit's is
-- the app's own; offline and without gh nothing reaches GitHub, so those recover on the next tick.
local PAUSE_SECONDS = { rateLimited = 900, loggedOut = 60, offline = 0, ghNotFound = 0, other = 300 }
-- A shell variable holds 4096 bytes and there are 64 for every widget together.
local PIECE_BYTES = 4096
local MAX_PIECES = 40
local MESSAGE_BYTES = 500

-- OmniWM keeps 64 KiB of output, so the indentation of the pretty-printed JSON goes first. A line break inside a
-- JSON string is always escaped, so only formatting is removed.
local SCRIPT = [[PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export LC_ALL=en_US.UTF-8
prinbox inbox --format json "$@" | sed 's/^ *//' | tr -d '\n']]

local function set(key, value)
    omniwm.dispatch("shell", "set", "prinbox." .. key, value)
end

--- The longest prefix from `from` within `limit` bytes that ends on a whole UTF-8 character.
local function piece(text, from, limit)
    local to = math.min(from + limit - 1, #text)
    while to < #text and to > from do
        local following = string.byte(text, to + 1)
        if following < 0x80 or following >= 0xC0 then
            break
        end
        to = to - 1
    end
    return string.sub(text, from, to)
end

local function publish(text)
    local pieces, from = {}, 1
    while from <= #text do
        pieces[#pieces + 1] = piece(text, from, PIECE_BYTES)
        from = from + #pieces[#pieces]
    end
    if #pieces > MAX_PIECES then
        return "The inbox is too large to show"
    end
    for index, value in ipairs(pieces) do
        set(tostring(index), value)
    end
    -- Last, so the widget never joins the new count with old pieces.
    set("head", #pieces .. ":" .. #text)
    return nil
end

local function problem(result)
    if result.status ~= "exited" then
        return "prinbox did not finish: " .. (result.error or result.status)
    end
    if result.stdoutTruncated then
        return "The inbox is too large to show"
    end
    if result.stdout == "" then
        local message = string.gsub(result.stderr, "%s+$", "")
        return message ~= "" and message or "prinbox printed nothing"
    end
    return nil
end

local running = false
-- From the click until the forced run it asked for is done.
local refreshing = false
-- After a failed fetch: when to ask GitHub again, and the check the failed run still had.
local pause = nil

local function checkedAt(text)
    return string.match(text, '"checkedAt" ?: ?"([^"]*)"')
end

--- A quote inside a JSON string is escaped, so a title cannot look like a key.
local function pauseAfter(text)
    local code = string.match(text, '"error" ?: ?{"code" ?: ?"(%a+)"')
    local seconds = code and (PAUSE_SECONDS[code] or PAUSE_SECONDS.other) or 0
    return seconds > 0 and { ends = os.time() + seconds, checkedAt = checkedAt(text) } or nil
end

local function show(result)
    local message = problem(result) or publish(result.stdout)
    set("problem", message and piece(message, 1, MESSAGE_BYTES) or "")
    pause = pauseAfter(result.stdout)
end

local function run(arguments, done)
    local argv = { "/bin/sh", "-c", SCRIPT, "prinbox" }
    for _, argument in ipairs(arguments) do
        argv[#argv + 1] = argument
    end
    omniwm.launch(argv, function(result)
        running = false
        done(result)
        if refreshing and #arguments > 0 then
            run({}, show)
        else
            refreshing = false
            set("busy", "")
        end
    end)
    running = true
end

local function tick()
    if running then
        return
    end
    if pause and os.time() < pause.ends then
        -- The error stays on screen until another program, such as the app, has fetched.
        run({ "--cached" }, function(result)
            local checked = checkedAt(result.stdout)
            if checked and checked ~= pause.checkedAt then
                show(result)
            end
        end)
    else
        run({ "--max-age", tostring(MAX_AGE_SECONDS) }, show)
    end
end

omniwm.timer({ afterSeconds = 1 }, tick)
omniwm.timer({ everySeconds = EVERY_SECONDS }, tick)
omniwm.command("PRInbox: Refresh", function()
    if refreshing then
        return
    end
    refreshing = true
    set("busy", "1")
    if not running then
        run({}, show)
    end
end, { fromWidgets = true })

return {}
