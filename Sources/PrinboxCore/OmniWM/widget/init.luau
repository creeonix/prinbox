-- PRInbox for OmniWM, the visible half: the pull-request symbol with the count, and the inbox as its popout.
-- Written by `prinbox install omniwm`, which replaces it on the next run, so edits here are lost.
-- Draws what prinbox.luau publishes; it never runs a command itself (docs/omniwm.md).
-- Kept to the syntax Luau shares with LuaJIT, so Tests/Adapters/omniwm/run.lua can load it.

local look = require("../lib/look")

local JSON_VERSION = 1
local REFRESH = "PRInbox: Refresh"
-- `ui.popout` and `popout = true` cannot do this for a row: beside a click handler OmniWM only honors them in the bar.
local CLOSE = "shell toggle prinbox"
local APP_MENU = "status-item activate io.github.creeonix.prinbox#0 native 1"
local WIDTH = 460
local PAD = 6
local INNER = WIDTH - 2 * PAD
local MARKS = 64
local PIECE_GAP = 3
local MIN_PIECE = 16
local LIST_HEIGHT = 560
local ROW_HEIGHT = 44
local HEADING_HEIGHT = 34
local MORE_HEIGHT = 26
local SPIN_SECONDS = 1

-- Outlines, not the app's filled circles: OmniWM tints every layer of a symbol, which hides the inner mark.
local CI = {
    success = { "checkmark.circle", "success", "CI passed" },
    failure = { "xmark.circle", "error", "CI failed" },
    pending = { "circle.dotted", "warning", "CI running" },
}
local REVIEW = {
    approved = { "person.fill.checkmark", "success", "Approved" },
    changesRequested = { "person.fill.xmark", "error", "Changes requested" },
}
local MERGE = {
    ready = { "arrow.triangle.merge", "success", "Ready to merge" },
    conflicts = { "arrow.triangle.merge", "error", "Merge conflicts" },
}

-- What a row asks for: red is broken, yellow wants an answer, green can go.
local REASON = {
    changesRequested = "error",
    ciRed = "error",
    mergeConflicts = "error",
    awaitingReply = "warning",
    mentioned = "warning",
    openThreads = "warning",
    readyToMerge = "success",
}
-- These reasons are about your verdict, and its sentence says more: "2 commits since you approved".
local SINCE = { pushedSinceApproval = true, pushedSinceChangesRequested = true, reReviewRequested = true }
local VERDICT = { approved = "success", changesRequested = "error" }
-- The app's VerdictCue: these two hold your own pull requests, which your verdict never colors.
local OWN = { yourPRs = true, waitingOnOthers = true }

--- JSON null decodes to a truthy sentinel.
local function known(value)
    if value == nil or value == json.null then
        return nil
    end
    return value
end

--- One line without control characters or bidi overrides, as the app's RowText.flattened.
local function flatten(text)
    text = string.gsub(tostring(text), "\194[\128-\159]", " ")
    text = string.gsub(text, "\226\128[\170-\174]", " ")
    text = string.gsub(text, "\226\129[\166-\169]", " ")
    text = string.gsub(text, "[%c%s]+", " ")
    return (string.match(text, "^ ?(.-) ?$"))
end

--- The document, or why it cannot be drawn.
local function parse(text)
    local document = json.decode(text)
    if type(document) ~= "table" then
        return nil, "prinbox printed something that is not JSON"
    end
    if document.version ~= JSON_VERSION then
        return nil, "prinbox prints JSON version " .. tostring(document.version) .. "; this widget reads version "
            .. JSON_VERSION .. ". Run: prinbox install omniwm"
    end
    return document, nil
end

--- The published inbox, or the last good one while an update is half written, and the feed's own problem.
local function read(ctx)
    local vars, state = ctx.data.vars or {}, ctx.state
    local problem = vars["prinbox.problem"]
    if problem == "" then
        problem = nil
    end
    local count, size = string.match(vars["prinbox.head"] or "", "^(%d+):(%d+)$")
    if count then
        local pieces = {}
        for index = 1, tonumber(count) do
            pieces[index] = vars["prinbox." .. index] or ""
        end
        local text = table.concat(pieces)
        if #text == tonumber(size) and text ~= state.text then
            local document, failure = parse(text)
            state.text, state.failure = text, failure
            state.document = document or state.document
        end
    end
    return state.document, problem or state.failure
end

local function errorText(document, problem)
    local failure = document and known(document.error)
    return problem or (failure and failure.message)
end

--- Before the first successful fetch the command prints an empty document, which says nothing about the inbox.
local function fetched(document)
    return document and known(document.checkedAt) and document or nil
end

local function filter(document)
    local repositories = known(document.defaultRepositories)
    return repositories and #repositories > 0 and flatten(table.concat(repositories, ", ")) or nil
end

--- Seconds since 1970 of an ISO 8601 UTC date (days from civil, Howard Hinnant).
local function epoch(iso)
    local y, m, d, h, min, s = string.match(iso or "", "^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+):(%d+)Z$")
    if not y then
        return nil
    end
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if m <= 2 then
        y = y - 1
    end
    local era = math.floor(y / 400)
    local yearOfEra = y - era * 400
    local dayOfYear = math.floor((153 * ((m + 9) % 12) + 2) / 5) + d - 1
    local dayOfEra = yearOfEra * 365 + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100) + dayOfYear
    return (era * 146097 + dayOfEra - 719468) * 86400 + tonumber(h) * 3600 + tonumber(min) * 60 + tonumber(s)
end

local function mark(kind)
    if not kind then
        return nil
    end
    return look.glyph{ name = kind[1], size = 12, color = kind[2], help = kind[3] }
end

--- One line of a row: pieces of text, cut where the room ends, then the marks. A row does not shrink its children,
--- so each piece is measured and the next one gets what is left.
local function line(ctx, pieces, marks)
    local left = INNER - (#marks > 0 and MARKS or 0)
    local text = { gap = PIECE_GAP, grow = 1 }
    for _, piece in ipairs(pieces) do
        if left < MIN_PIECE then
            break
        end
        piece.maxWidth = left
        text[#text + 1] = look.text(piece)
        left = left - ctx.format.measure(piece.text, { size = piece.size, weight = piece.weight }) - PIECE_GAP
    end
    local right = { gap = 5 }
    for _, item in ipairs(marks) do
        right[#right + 1] = item
    end
    return ui.row{ w = INNER, gap = 6, ui.row(text), ui.row(right) }
end

local function present(...)
    local out = {}
    for index = 1, select("#", ...) do
        local item = select(index, ...)
        if item then
            out[#out + 1] = item
        end
    end
    return out
end

--- The fact line: quiet, except for the reason the row is here.
local function facts(pull, review)
    local since = review and SINCE[pull.reason] and known(review.since)
    local color = since and VERDICT[review.state] or REASON[pull.reason]
    local parts = { pull.age }
    local stack = known(pull.stack)
    if stack then
        parts[#parts + 1] = "stack " .. stack.position .. "/" .. stack.size
    end
    if pull.isDraft then
        parts[#parts + 1] = "draft"
    end
    if pull.snoozed then
        parts[#parts + 1] = "snoozed"
    end
    local function quiet(text)
        return { text = flatten(text), size = 11, color = "mutedForeground" }
    end
    return {
        quiet(string.match(pull.repository, "[^/]+$") .. " #" .. pull.number .. " ·"),
        { text = flatten(since or pull.reasonText), size = 11, weight = "medium",
            color = color or "secondaryForeground" },
        quiet("· " .. table.concat(parts, " · ")),
    }
end

local function comments(count, pending)
    if not count then
        return nil
    end
    local color = pending > 0 and "accent" or "secondaryForeground"
    return ui.row{ gap = 3, help = count == 1 and "1 comment" or count .. " comments",
        look.text{ text = tostring(count), size = 11, color = color },
        look.glyph{ name = "bubble.left", size = 11, color = color } }
end

local function link(key, url, props)
    props.key = key
    props.w = WIDTH
    props.pad = PAD
    props.gap = 2
    props.center = false
    props.radius = look.radius(8)
    props.hover = look.hover
    props.onClick = function()
        omniwm.open(url)
        omniwm.run(CLOSE)
    end
    return ui.column(props)
end

local function row(ctx, pull, kind)
    local marks, review = pull.marks, known(pull.yourReview)
    local title = flatten(pull.title)
    local verdict = review and not OWN[kind] and VERDICT[review.state]
    return link(pull.id, (review and known(review.sinceReviewUrl)) or pull.url, {
        help = pull.repository .. " #" .. pull.number .. ": " .. title,
        opacity = pull.snoozed and 0.6 or 1,
        fill = verdict and verdict .. "/0.11" or nil,
        line(ctx, { { text = title, size = 13, weight = "semibold" } },
            present(comments(known(marks.comments), pull.pendingReplies or 0), mark(REVIEW[known(marks.review)]))),
        line(ctx, facts(pull, review),
            present(mark(CI[known(marks.ci)]), mark(MERGE[known(marks.merge)]))),
    })
end

local function heading(section)
    return ui.row{ key = "section:" .. section.kind, w = WIDTH, h = HEADING_HEIGHT, pad = PAD, gap = 7,
        look.text{ text = section.title, size = 13, weight = "bold", color = "accent" },
        ui.stack{ h = 16, radius = 8, fill = "accent/0.16",
            ui.row{ ui.box{ w = 6, h = 1 },
                look.text{ text = tostring(section.count), size = 11, weight = "semibold", color = "accent" },
                ui.box{ w = 6, h = 1 } } } }
end

local function list(ctx, document)
    local rows, height = { w = WIDTH, center = false }, 0
    for _, section in ipairs(document.sections) do
        if #section.rows > 0 or section.moreCount > 0 then
            rows[#rows + 1] = heading(section)
            height = height + HEADING_HEIGHT
            for _, pull in ipairs(section.rows) do
                rows[#rows + 1] = row(ctx, pull, section.kind)
                height = height + ROW_HEIGHT
            end
            if section.moreCount > 0 then
                rows[#rows + 1] = link("more:" .. section.kind, section.moreUrl, {
                    look.text{ text = section.moreCount .. " more on GitHub", size = 11, color = "accent" } })
                height = height + MORE_HEIGHT
            end
        end
    end
    if #rows == 0 then
        return look.text{ size = 13, color = "secondaryForeground", maxWidth = INNER, lines = 3,
            text = "Nothing waiting on you" .. (filter(document) and " in " .. filter(document) or "") .. "." }
    end
    if height > LIST_HEIGHT then
        rows.h = LIST_HEIGHT
        rows.scroll = true
    end
    return ui.column(rows)
end

function render(ctx)
    local document, problem = read(ctx)
    local scale = look.scale(ctx)
    local message = errorText(document, problem)
    document = fetched(document)
    local count = document and document.badge or 0
    local title = message and "!" or (not document and "…") or (count > 0 and tostring(count)) or nil
    local props = {
        onClick = ui.popout,
        onRightClick = APP_MENU,
        help = "PRInbox: " .. (message or (not document and "loading")
            or (count > 0 and count .. " waiting on you") or "nothing waiting on you"),
        opacity = (message or count > 0) and 1 or 0.5,
        look.barGlyph(ctx, { name = "arrow.triangle.pull", color = message and "error" or nil }),
    }
    if title then
        props[#props + 1] = look.text{ text = title, size = 13 * scale, weight = "medium",
            color = message and "error" or nil }
    end
    return look.bar(ctx, props)
end

function popout(ctx)
    local document, problem = read(ctx)
    local message = errorText(document, problem)
    document = fetched(document)
    local checked = document and epoch(document.checkedAt)
    local busy = (ctx.data.vars or {})["prinbox.busy"] == "1"
    local panel = { gap = 8 }
    panel[1] = ui.row{ w = WIDTH, pad = PAD, gap = 8,
        look.text{ text = document and document.badge .. " waiting on you" or "PRInbox", size = 15,
            weight = "bold", grow = 1 },
        look.text{ text = busy and "Refreshing…" or checked and "Updated " .. (ctx.format.date(checked, "jmm") or "") or "", size = 11,
            color = "secondaryForeground" },
        ui.box{ key = "refresh", pad = 4, radius = look.radius(6), hover = look.hover, help = "Refresh now",
            onClick = function()
                omniwm.invokeFlexCommand(REFRESH)
            end,
            look.glyph{ name = "arrow.clockwise", size = 12, color = busy and "accent" or "secondaryForeground",
                loop = busy and { rotate = { 0, 360, SPIN_SECONDS } } or nil } } }
    if message then
        panel[#panel + 1] = look.text{ text = flatten(message), size = 12, color = "error", lines = 4,
            maxWidth = INNER }
    end
    if document then
        if filter(document) then
            panel[#panel + 1] = look.text{ text = filter(document), size = 11, color = "mutedForeground",
                maxWidth = INNER }
        end
        panel[#panel + 1] = list(ctx, document)
    end
    return look.panel(ctx, panel)
end
