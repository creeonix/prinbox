-- The OmniWM adapter against stubs of OmniWM's two Lua hosts. Both files keep to the syntax Luau shares with
-- LuaJIT, so Neovim runs them: nvim --clean -l Tests/Adapters/omniwm/run.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h:h")
local failures, count = 0, 0

local function test(name, body)
  count = count + 1
  local ok, err = pcall(body)
  if not ok then
    failures = failures + 1
    print("FAILED " .. name .. ": " .. tostring(err))
  end
end

local function equal(actual, expected, what)
  if not vim.deep_equal(actual, expected) then
    error((what or "value") .. ": expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(actual), 2)
  end
end

local function load_with(path, env)
  local chunk = assert(loadfile(root .. "/" .. path))
  setfenv(chunk, setmetatable(env, { __index = _G }))
  return chunk()
end

-- init.luau's side: runs the command, publishes its output as shell variables.
local function feed()
  local host = { vars = {}, launches = {}, timers = {}, commands = {}, sets = 0, now = 1000 }
  load_with("Sources/PrinboxCore/OmniWM/prinbox.luau", {
    os = { time = function() return host.now end },
    omniwm = {
      timer = function(when, run) table.insert(host.timers, { when = when, run = run }) end,
      command = function(name, run, options) host.commands[name] = { run = run, options = options } end,
      launch = function(argv, done) table.insert(host.launches, { argv = argv, done = done }) end,
      dispatch = function(kind, action, key, value)
        assert(kind == "shell" and action == "set", "only shell set")
        assert(#value <= 4096, "a value holds 4096 bytes, got " .. #value)
        assert(vim.fn.strtrans(value) == vim.fn.strtrans(vim.fn.iconv(value, "utf-8", "utf-8")), "whole characters")
        host.sets = host.sets + 1
        host.vars[key] = value
      end,
    },
  })
  function host.finish(result)
    local job = table.remove(host.launches, 1)
    job.done(vim.tbl_extend("keep", result, {
      status = "exited", code = 0, stdout = "", stderr = "", stdoutTruncated = false, stderrTruncated = false,
    }))
    return job.argv
  end
  return host
end

local opened, flex, ran
local function element(kind)
  return function(props) props.kind = kind; return props end
end

-- The widget's side. `ui` returns its props, so a test walks the tree.
local function widget()
  opened, flex, ran = {}, {}, {}
  local env = {
    ui = {
      row = element("row"), column = element("column"), box = element("box"), text = element("text"),
      symbol = element("symbol"), stack = element("stack"), popout = "POPOUT",
    },
    json = { null = vim.NIL, decode = function(text)
      local ok, value = pcall(vim.json.decode, text)
      if ok then return value end
      return nil, value
    end },
    omniwm = {
      open = function(url) table.insert(opened, url) end,
      invokeFlexCommand = function(name) table.insert(flex, name) end,
      run = function(command) table.insert(ran, command) end,
    },
  }
  env.require = function(path)
    assert(path == "../lib/look", path)
    return {
      hover = "hover",
      scale = function() return 1 end,
      radius = function(value) return value end,
      text = env.ui.text, glyph = env.ui.symbol,
      barGlyph = function(_, props) return env.ui.symbol(props) end,
      bar = function(_, props) return env.ui.row(props) end,
      panel = function(_, props) return env.ui.column(props) end,
    }
  end
  load_with("Sources/PrinboxCore/OmniWM/widget/init.luau", env)
  return env
end

local function context(vars, state)
  return { data = { vars = vars }, state = state or {}, format = {
    date = function(seconds) return "@" .. seconds end,
    measure = function(text) return #text * 6, 14 end,
  } }
end

local function walk(node, visit)
  if type(node) ~= "table" then return end
  visit(node)
  for _, child in ipairs(node) do walk(child, visit) end
end

local function texts(tree)
  local out = {}
  walk(tree, function(node) if node.kind == "text" then table.insert(out, node.text) end end)
  return out
end

local function find(tree, key)
  local found
  walk(tree, function(node) if node.key == key then found = node end end)
  return assert(found, "no element with key " .. key)
end

-- A line is drawn in pieces, one per color.
local function joined(tree)
  return table.concat(texts(tree), " ")
end

local function piece(tree, text)
  local found
  walk(tree, function(node) if node.kind == "text" and node.text == text then found = node end end)
  return assert(found, "no text " .. text)
end

local function has(tree, text)
  return vim.tbl_contains(texts(tree), text)
end

local function pull(fields)
  return vim.tbl_extend("force", {
    id = "PR_1", number = 7, title = "Fix the bar", url = "https://github.com/acme/web/pull/7",
    repository = "acme/web", reasonText = "Review requested", age = "2d", isDraft = false, snoozed = false,
    stack = vim.NIL, yourReview = vim.NIL, pendingReplies = 0,
    marks = { comments = vim.NIL, ci = vim.NIL, review = vim.NIL, merge = vim.NIL },
  }, fields or {})
end

local function document(rows, fields)
  return vim.json.encode(vim.tbl_extend("force", {
    version = 1, badge = #rows, checkedAt = "1970-01-02T00:01:00Z", error = vim.NIL,
    sections = {
      { kind = "needsReview", title = "Needs your review", count = #rows, moreCount = 0, moreUrl = "https://more", rows = rows },
      { kind = "mentions", title = "Mentions", count = 0, moreCount = 0, moreUrl = "https://none", rows = {} },
    },
  }, fields or {}))
end

local function published(text)
  local host = feed()
  host.timers[1].run()
  host.finish({ stdout = text })
  return host.vars, host
end

test("the feed starts at load, repeats, and serves the cache", function()
  local host = feed()
  equal(host.timers[1].when, { afterSeconds = 1 }, "first timer")
  equal(host.timers[2].when, { everySeconds = 30 }, "second timer")
  host.timers[2].run()
  local argv = host.finish({ stdout = document({}) })
  equal({ argv[1], argv[2] }, { "/bin/sh", "-c" })
  equal({ argv[#argv - 1], argv[#argv] }, { "--max-age", "420" }, "above the app's 300 s interval")
end)

-- As the command prints it: sorted keys, the error after the check it kept.
local function failed(code, checked)
  return ('{"badge" : 0,"checkedAt" : %s,"error" : {"code" : "%s","help" : null,"message" : "No"},"sections" : [],"version" : 1}')
    :format(checked and '"' .. checked .. '"' or "null", code)
end

local function asked(host)
  host.timers[2].run()
  local argv = host.launches[1].argv
  return argv[#argv]
end

test("after a failed fetch the timer leaves GitHub alone for a while", function()
  for code, seconds in pairs({ rateLimited = 900, githubUnavailable = 300, loggedOut = 60 }) do
    local host = feed()
    host.timers[1].run()
    host.finish({ stdout = failed(code, "2026-01-01T00:00:00Z") })
    host.now = host.now + seconds - 1
    equal(asked(host), "--cached", code)
    host.finish({ stdout = document({ pull() }, { checkedAt = "2026-01-01T00:00:00Z" }) })
    equal(host.vars["prinbox.1"], failed(code, "2026-01-01T00:00:00Z"), "the error stays on screen")
    host.now = host.now + 1
    equal(asked(host), "420", code .. " later")
  end
end)

test("without a connection or gh there is nothing to spare, so the timer keeps trying", function()
  for _, code in ipairs({ "offline", "ghNotFound" }) do
    local host = feed()
    host.timers[1].run()
    host.finish({ stdout = failed(code) })
    equal(asked(host), "420", code)
  end
end)

test("a fetch by the app ends the pause", function()
  local host = feed()
  host.timers[1].run()
  host.finish({ stdout = failed("timedOut", "2026-01-01T00:00:00Z") })
  equal(asked(host), "--cached")
  local fresh = document({ pull() }, { checkedAt = "2026-01-01T00:05:00Z" }):gsub('":', '" : ')
  host.finish({ stdout = fresh })
  equal(host.vars["prinbox.1"], fresh, "published")
  equal(asked(host), "420")
end)

test("a refresh asked for during a run happens after it", function()
  local host = feed()
  host.timers[1].run()
  host.commands["PRInbox: Refresh"].run()
  host.commands["PRInbox: Refresh"].run()
  equal(#host.launches, 1, "one at a time")
  host.finish({ stdout = document({}) })
  equal(#host.launches, 1, "then the refresh")
  equal(vim.tbl_contains(host.finish({ stdout = document({}) }), "--max-age"), false, "serves the cache")
  equal(#host.launches, 0, "once")
end)

test("one run at a time", function()
  local host = feed()
  host.timers[1].run()
  host.timers[2].run()
  equal(#host.launches, 1, "launches")
  host.finish({ stdout = document({}) })
  host.timers[2].run()
  equal(#host.launches, 1, "launches after the first finished")
end)

test("the refresh command is callable from the widget and fetches", function()
  local host = feed()
  equal(host.commands["PRInbox: Refresh"].options, { fromWidgets = true })
  host.commands["PRInbox: Refresh"].run()
  equal(vim.tbl_contains(host.finish({ stdout = document({}) }), "--max-age"), false, "serves the cache")
end)

test("a refresh shows until its answer is in, a timer run does not", function()
  local host = feed()
  local refresh = host.commands["PRInbox: Refresh"].run
  host.vars["prinbox.busy"] = "1" -- left by a reload in the middle of a refresh
  host.timers[1].run()
  host.finish({ stdout = document({ pull() }) })
  equal(host.vars["prinbox.busy"], "", "timer")
  host.timers[2].run()
  refresh()
  equal(host.vars["prinbox.busy"], "1", "at once, even when it has to wait")
  host.finish({ stdout = document({ pull() }) })
  equal(host.vars["prinbox.busy"], "1", "until its own run")
  refresh()
  local env = widget()
  local panel = env.popout(context(host.vars))
  equal(has(panel, "Refreshing…"), true, "text")
  local icon = find(panel, "refresh")[1]
  equal({ icon.color, icon.loop.rotate[2] }, { "accent", 360 }, "spins")
  host.finish({ code = 1, stdout = document({ pull() }) })
  equal(host.vars["prinbox.busy"], "", "done")
  equal(#host.launches, 0, "a click during a refresh does not ask again")
  panel = env.popout(context(host.vars))
  equal(has(panel, "Refreshing…"), false)
  equal(find(panel, "refresh")[1].loop, nil, "still")
end)

test("a long inbox with non-ASCII titles survives the 4096-byte variables", function()
  local rows = {}
  for index = 1, 40 do
    rows[index] = pull({ id = "PR_" .. index, number = index, title = ("Größe – 修正 %d "):format(index):rep(6) })
  end
  local vars = published(document(rows))
  local env = widget()
  env.render(context(vars))
  equal(has(env.popout(context(vars)), vim.trim(rows[40].title)), true, "the last title")
end)

test("a missing command shows its message and keeps the last rows", function()
  local vars, host = published(document({ pull() }))
  host.timers[2].run()
  host.finish({ code = 127, stderr = "sh: prinbox: command not found\n" })
  local env = widget()
  local panel = env.popout(context(vars))
  equal(has(panel, "sh: prinbox: command not found"), true, "message")
  equal(has(panel, "Fix the bar"), true, "last rows")
  equal(has(env.render(context(vars)), "!"), true, "bar mark")
  host.timers[2].run()
  host.finish({ stdout = document({ pull() }) })
  equal(has(env.render(context(vars)), "!"), false, "cleared by the next good run")
end)

test("a run that times out or overflows is a problem, not an empty inbox", function()
  for _, result in ipairs({ { status = "timed-out", error = "deadline" }, { stdout = "{", stdoutTruncated = true } }) do
    local host = feed()
    host.timers[1].run()
    host.finish(result)
    equal(host.vars["prinbox.head"], nil, "head")
    equal(host.vars["prinbox.problem"] ~= "", true, "problem")
  end
end)

test("the bar shows the symbol with the count, opens the popout, dims at zero, waits before the first run", function()
  local env = widget()
  local bar = env.render(context((published(document({ pull(), pull({ id = "PR_2" }) })))))
  equal(bar.onClick, "POPOUT")
  equal(bar[1].name, "arrow.triangle.pull")
  equal(texts(bar), { "2" })
  local idle = env.render(context((published(document({})))))
  equal(texts(idle), {}, "no number at zero")
  equal(idle.opacity < 1, true, "dimmed")
  equal(texts(env.render(context({}))), { "…" })
end)

test("output that is not JSON, or another version of it, is said and keeps the last rows", function()
  local env, state = widget(), {}
  env.render(context((published(document({ pull() }))), state))
  for text, message in pairs({
    ['{"badge" :'] = "prinbox printed something that is not JSON",
    [document({}, { version = 2, sections = vim.NIL })] =
      "prinbox prints JSON version 2; this widget reads version 1. Run: prinbox install omniwm",
  }) do
    local vars = published(text)
    equal(has(env.render(context(vars, state)), "!"), true, "bar mark")
    local panel = env.popout(context(vars, state))
    equal(has(panel, message), true, message)
    equal(has(panel, "Fix the bar"), true, "last rows")
  end
  env.render(context((published(document({}))), state))
  equal(has(env.render(context((published(document({}))), state)), "!"), false, "cleared by the next good one")
end)

test("before the first successful fetch nothing is claimed about the inbox", function()
  local env = widget()
  local problem = { code = "loggedOut", message = "Sign in to GitHub", help = vim.NIL }
  local panel = env.popout(context((published(document({}, { checkedAt = vim.NIL, error = problem })))))
  equal(texts(panel), { "PRInbox", "", "Sign in to GitHub" })
  equal(texts(env.render(context((published(document({}, { checkedAt = vim.NIL })))))), { "…" }, "no cache yet")
end)

test("a filtered inbox says so", function()
  local env = widget()
  local filter = { defaultRepositories = { "acme/web", "globex/*" } }
  equal(has(env.popout(context((published(document({ pull() }, filter))))), "acme/web, globex/*"), true, "header")
  equal(has(env.popout(context((published(document({}, filter))))), "Nothing waiting on you in acme/web, globex/*."), true)
  equal(has(env.popout(context((published(document({})))) ), "Nothing waiting on you."), true)
end)

test("a title cannot reorder or break its line", function()
  local env = widget()
  local title = "Fix\n the \226\128\174rab\226\129\166 \194\133bar – 修正"
  local row = find(env.popout(context((published(document({ pull({ title = title }) }))))), "PR_1")
  equal(texts(row)[1], "Fix the rab bar – 修正")
  equal(row.help, "acme/web #7: Fix the rab bar – 修正")
end)

test("a half-written update keeps the last good inbox", function()
  local vars = published(document({ pull() }))
  local env, state = widget(), {}
  env.render(context(vars, state))
  local torn = vim.tbl_extend("force", vars, { ["prinbox.1"] = "{\"badge\":" })
  equal(has(env.render(context(torn, state)), "1"), true)
end)

test("a row opens its pull request and closes the popout", function()
  local env = widget()
  local vars = published(document({ pull() }))
  local row = find(env.popout(context(vars)), "PR_1")
  row.onClick()
  equal(opened, { "https://github.com/acme/web/pull/7" })
  equal(ran, { "shell toggle prinbox" }, "closes")
  equal(joined(row), "Fix the bar web #7 · Review requested · 2d", "facts")
end)

test("your verdict does not hide why a row is there now", function()
  local env = widget()
  local review = { state = "approved", since = "you approved", sinceReviewUrl = vim.NIL }
  local row = find(env.popout(context((published(document({
    pull({ reason = "awaitingReply", reasonText = "Awaiting your reply", yourReview = review }) }))))), "PR_1")
  equal(piece(row, "Awaiting your reply").color, "warning")
end)

test("a row whose diff moved since your review opens that diff and says so", function()
  local env = widget()
  local review = { state = "approved", since = "2 commits since you approved", sinceReviewUrl = "https://github.com/acme/web/pull/7/files/a..b" }
  local row = find(env.popout(context((published(document({ pull({ reason = "pushedSinceApproval", yourReview = review }) }))))), "PR_1")
  row.onClick()
  equal(opened, { review.sinceReviewUrl })
  equal(piece(row, review.since).color, "success")
  equal(joined(row), "Fix the bar web #7 · 2 commits since you approved · 2d", "facts")
end)

test("the title is heavy, the facts are quiet and the reason has the color of what it asks for", function()
  local env = widget()
  local cases = { ciRed = "error", mergeConflicts = "error", readyToMerge = "success", openThreads = "warning",
    waitingForReview = "secondaryForeground" }
  for reason, color in pairs(cases) do
    local row = find(env.popout(context((published(document({ pull({ reason = reason }) }))))), "PR_1")
    equal(piece(row, "Fix the bar").weight, "semibold")
    equal(piece(row, "web #7 ·").color, "mutedForeground")
    equal(piece(row, "Review requested").color, color, reason)
  end
end)

test("your verdict colors the row, but not in the sections that hold your own", function()
  local env = widget()
  local function fill(kind, state)
    local rows = { pull({ yourReview = { state = state, since = "rewritten since", sinceReviewUrl = vim.NIL } }) }
    local sections = { { kind = kind, title = "S", count = 1, moreCount = 0, moreUrl = "https://more", rows = rows } }
    return find(env.popout(context((published(document(rows, { sections = sections }))))), "PR_1").fill
  end
  equal(fill("takeAnotherLook", "approved"), "success/0.11")
  equal(fill("takeAnotherLook", "changesRequested"), "error/0.11")
  equal(fill("takeAnotherLook", "commented"), nil)
  equal(fill("yourPRs", "approved"), nil)
  equal(fill("waitingOnOthers", "approved"), nil)
end)

test("a section heading is bold and colored", function()
  local env = widget()
  local heading = find(env.popout(context((published(document({ pull() }))))), "section:needsReview")
  local title = piece(heading, "Needs your review")
  equal({ title.weight, title.color }, { "bold", "accent" })
  equal(has(heading, "1"), true, "count")
end)

test("a long line of facts stays inside the panel", function()
  local env = widget()
  local long = { reasonText = ("long "):rep(30), repository = "acme/a-repository-with-a-long-name" }
  local row = find(env.popout(context((published(document({ pull(long) }))))), "PR_1")
  walk(row, function(node)
    local width = 0
    for _, child in ipairs(node) do
      if child.kind == "text" then width = width + math.min(#child.text * 6, child.maxWidth or math.huge) end
    end
    equal(width <= row.w, true, "width " .. width)
  end)
end)

test("empty sections are left out; a capped one links to GitHub", function()
  local env = widget()
  local sections = { { kind = "yourPRs", title = "Your PRs", count = 10, moreCount = 2, moreUrl = "https://more", rows = { pull() } } }
  local panel = env.popout(context((published(document({}, { sections = sections })))))
  equal(has(panel, "Mentions"), false)
  local more = find(panel, "more:yourPRs")
  equal(has(more, "2 more on GitHub"), true)
  more.onClick()
  equal(opened, { "https://more" })
  equal(ran, { "shell toggle prinbox" }, "closes")
end)

test("the header has the count, the time and a refresh button; an error from GitHub is shown", function()
  local env = widget()
  local problem = { code = "offline", message = "GitHub is unreachable", help = vim.NIL }
  local panel = env.popout(context((published(document({ pull() }, { error = problem })))))
  equal(has(panel, "1 waiting on you"), true)
  equal(has(panel, "Updated @86460"), true, "epoch of checkedAt")
  equal(has(panel, "GitHub is unreachable"), true)
  find(panel, "refresh").onClick()
  equal(flex, { "PRInbox: Refresh" })
  equal(ran, {}, "stays open")
end)

io.stdout:write(("omniwm: %d tests, %d failed\n"):format(count, failures))
os.exit(failures == 0 and 0 or 1)
