-- Rex config migrated from Ghostty. No key bindings to set.

-- Ticket sessions.
--
-- `ticket` creates a session for a Linear ticket. Its first tab runs Claude.
-- Claude creates the worktree, then runs `ticket_tabs` to add the nvim tab
-- and the shell tab in that worktree. `ticket_tabs` also adds the activity
-- strip below the Claude pane.
--
-- The repos you used before are saved in STATE_FILE, most recent first.

local SHELL = "com.superlogical.terminal.shell"
local FISH = "/opt/homebrew/bin/fish"
local HOME = os.getenv("HOME")
local STATE_DIR = HOME .. "/.local/state/rex"
local STATE_FILE = STATE_DIR .. "/ticket-repos"
local MAX_REPOS = 20

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function expand_home(path)
  if path == "~" then return HOME end
  if path:sub(1, 2) == "~/" then return HOME .. path:sub(2) end
  return path
end

local function basename(path)
  return path:match("([^/]+)/*$") or path
end

local function load_repos()
  local file = io.open(STATE_FILE, "r")
  if file == nil then return {} end
  local repos = {}
  for line in file:lines() do
    if line ~= "" then repos[#repos + 1] = line end
  end
  file:close()
  return repos
end

local function save_repos(repos)
  rex.exec({ "mkdir", "-p", STATE_DIR })
  local file = io.open(STATE_FILE, "w")
  if file == nil then return end
  file:write(table.concat(repos, "\n"), "\n")
  file:close()
end

-- Put `repo` first in the saved list. Remove it when `keep` is false.
local function update_repos(repo, keep)
  local repos = {}
  if keep then repos[1] = repo end
  for _, path in ipairs(load_repos()) do
    if path ~= repo and #repos < MAX_REPOS then repos[#repos + 1] = path end
  end
  save_repos(repos)
end

-- Return the main checkout of the repo that holds `path`.
local function resolve_repo(path)
  local r = rex.exec({
    "git", "-C", path, "rev-parse", "--path-format=absolute", "--git-common-dir",
  })
  if r == nil or not r.ok then return nil, "not a git repository: " .. path end
  local root = trim(r.stdout):match("^(.*)/%.git$")
  if root == nil then return nil, "no main checkout for: " .. path end
  return root
end

-- Return the worktrees of `repo` as a list of { path, branch }.
local function list_worktrees(repo)
  local r, err = rex.exec({ "git", "-C", repo, "worktree", "list", "--porcelain" })
  if r == nil then return nil, err end
  if not r.ok then return nil, r.stderr end
  local worktrees, current = {}, nil
  for line in (r.stdout .. "\n"):gmatch("(.-)\n") do
    local path = line:match("^worktree (.+)$")
    local branch = line:match("^branch refs/heads/(.+)$")
    if path then
      current = { path = path, branch = "" }
      worktrees[#worktrees + 1] = current
    elseif branch and current then
      current.branch = branch
    end
  end
  return worktrees
end

local function valid_id(id)
  return id:match("^%a+%-%d+$") ~= nil
end

-- A path in the prompt sits inside single quotes in the shell and inside
-- double quotes in the prompt. Reject characters that break either.
local function valid_prompt_path(path)
  return path:find("['\"\r\n]") == nil
end

local function find_session(label)
  local result, err = rex.call("session.list")
  if result == nil then error(err, 0) end
  for _, session in ipairs(result.sessions or {}) do
    if session.label == label then return session.session_id end
  end
  return nil
end

-- Switch the app to the session. A CLI call (origin "api") has no app to switch.
local function show_session(ctx, session_id)
  if ctx.origin == "key" or ctx.origin == "palette" then
    rex.client.queue("session.select", { session_id = session_id })
  end
end

-- Return the main checkout of the repo that `repo_arg` names. Ask the user to
-- pick one when `repo_arg` is nil. Return nil when the user cancels the prompt.
-- Raise an error when the path is not a usable git repository.
local function choose_repo(repo_arg)
  local repo_input = repo_arg
  if repo_input == nil then
    local items = {}
    for _, path in ipairs(load_repos()) do
      items[#items + 1] = {
        id = path, title = basename(path), subtitle = path, icon = "folder",
      }
    end
    local choice, why = rex.ui.pick{
      title       = "Repository",
      placeholder = "Pick a repo or type a path",
      items       = items,
      allow_other = true,
    }
    if choice == nil then
      if why == "cancelled" then return nil end
      error("repository prompt failed: " .. tostring(why), 0)
    end
    if type(choice) == "table" then choice = choice.text end
    repo_input = choice
  end

  repo_input = expand_home(trim(repo_input))
  local repo, repo_err = resolve_repo(repo_input)
  if repo == nil then
    update_repos(repo_input, false)
    error(repo_err, 0)
  end
  if not valid_prompt_path(repo) then
    error("the repo path holds a quote or a newline: " .. repo, 0)
  end
  return repo
end

rex.action{
  name        = "ticket",
  title       = "Start Ticket Session",
  description = "Create a session for a Linear ticket. Claude sets up the worktree.",
  args        = { id = "string?", repo = "string?", agent = "string?" },
  run         = function(ctx, args)
    local repo = choose_repo(args.repo)
    if repo == nil then return end

    local id = args.id
    if id == nil then
      id = rex.ui.input{
        title       = "Linear ticket ID",
        placeholder = "REAL-1234",
        confirm     = "Start session",
      }
      if id == nil then return end
    end
    id = trim(id)
    if not valid_id(id) then
      error("not a ticket ID like REAL-1234: " .. id, 0)
    end

    update_repos(repo, true)

    local label = id:lower()
    local existing = find_session(label)
    if existing ~= nil then
      show_session(ctx, existing)
      return { session_id = existing, created = false }
    end

    local prompt = "Get Linear ticket " .. id .. "."
      .. " Create a git worktree for it."
      .. " Use the gitBranchName of the ticket as the branch name."
      .. " Enter the worktree."
      .. " Then run: rex do ticket_tabs id=" .. id .. ' repo="' .. repo .. '".'
      .. " Then read the ticket and gather the context you need from the codebase and from Linear."
      .. " Reply with the next steps."
      .. " If the ticket is unclear, ask me clarifying questions."
      .. " Do not start the implementation."
    local agent = args.agent or "claude"

    local created, err = rex.call("session.create", {
      label = label,
      initial_windows = {
        {
          window_label = "claude",
          layout = rex.layout.block{
            flavor  = SHELL,
            options = {
              command       = { FISH },
              cwd           = repo,
              initial_input = agent .. " '" .. prompt .. "'\r",
            },
          },
        },
      },
    })
    if created == nil then error(err, 0) end
    show_session(ctx, created.session_id)
    return { session_id = created.session_id, created = true }
  end,
}

-- Add the "Claude activity" strip below the Claude pane.
--
-- The strip runs rex/ticker.sh. The strip reads the log that rex/activity-hook.sh
-- writes. The log name comes from the Claude pane, so ticker.sh gets that block ID.
-- The strip is 3 rows tall. Rex does not make a pane smaller than 3 rows.
-- The ratio in new_split does not always apply, so resize_pane sets it again.
local TICKER = HOME .. "/dotfiles/rex/ticker.sh"
local TICKER_LABEL = "Claude activity"
local TICKER_RATIO = 0.95

local function find_claude_block(ctx)
  local view = rex.session.view{}
  if view ~= nil then
    for _, window in ipairs(view.windows or {}) do
      if window.label == "claude" and window.focused_block_id ~= nil then
        return window.focused_block_id
      end
    end
  end
  return ctx.block_id
end

-- Call visit(before_id, after_id, ratio) for each split in `view` that has a
-- block on each side. `view` is the result of rex.session.view.
local function each_split(view, visit)
  local function walk(node)
    if node == nil or node.split == nil then return end
    local before, after = node.split.before, node.split.after
    if before ~= nil and after ~= nil then
      visit(before.block_id, after.block_id, node.split.ratio)
    end
    walk(before)
    walk(after)
  end
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.layers or {}) do walk(layer.layout) end
  end
end

-- Return the ratio of the split between `claude` and `ticker`, or nil.
local function ticker_ratio(claude, ticker)
  local view = rex.session.view{}
  if view == nil then return nil end
  local found = nil
  each_split(view, function(before, after, ratio)
    if before == claude and after == ticker then found = ratio end
  end)
  return found
end

-- Add the strip below the block `claude`. Return the ID of the new block.
local function add_ticker(claude)
  if claude == nil then return nil, "no Claude pane found" end

  local split, err = rex.session.new_split{
    anchor_id = claude,
    direction = "vertical",
    side      = "after",
    ratio     = TICKER_RATIO,
    layout    = rex.layout.block{
      flavor  = SHELL,
      label   = TICKER_LABEL,
      options = { command = { TICKER, claude } },
    },
  }
  if split == nil then return nil, err end

  local ticker = split.block_ids[1]

  -- The ratio does not always hold. Set it again until it still holds after a wait.
  for _ = 1, 5 do
    local _, resize_err = rex.session.resize_pane{
      direction       = "vertical",
      before_block_id = claude,
      after_block_id  = ticker,
      ratio           = TICKER_RATIO,
    }
    if resize_err ~= nil then return nil, resize_err end
    -- Wait before the check. The app resets the ratio to 0.5 shortly after it makes
    -- the pane. The first check usually reads 0.5. The second check reads 0.95.
    rex.exec({ "sleep", "0.6" })
    local ratio = ticker_ratio(claude, ticker)
    if ratio ~= nil and math.abs(ratio - TICKER_RATIO) < 0.001 then return ticker end
  end
  return nil, "the strip did not keep its size"
end

-- Return the ID of the strip directly below the block `claude`, or nil.
-- `view` is the result of rex.session.view. The strip is the block labeled
-- TICKER_LABEL in the split below `claude`.
local function find_ticker(view, claude)
  local labels = {}
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.layers or {}) do
      for _, block in ipairs(layer.blocks or {}) do
        labels[block.block_id] = block.label
      end
    end
  end

  local found = nil
  each_split(view, function(before, after)
    if before == claude and after ~= nil and labels[after] == TICKER_LABEL then
      found = after
    end
  end)
  return found
end

-- Add the strip below the focused pane, or remove it when it is already there.
-- Run it in the pane that runs Claude. The hook keys the log on that pane.
rex.action{
  name        = "claude_activity",
  title       = "Toggle Claude Activity Strip",
  description = "Add or remove the activity strip below the focused Claude pane.",
  run         = function(ctx)
    local claude = ctx.block_id
    if claude == nil then error("no pane to attach the strip to", 0) end

    local view, view_err = rex.session.view{}
    if view == nil then error(view_err, 0) end

    local existing = find_ticker(view, claude)
    if existing ~= nil then
      local _, close_err = rex.call("block.close", {
        session_id = ctx.session_id,
        block_id   = existing,
      })
      if close_err ~= nil then error(close_err, 0) end
      return { closed = existing }
    end

    local ticker, err = add_ticker(claude)
    if ticker == nil then error(err, 0) end
    return { ticker = ticker }
  end,
}

rex.action{
  name        = "ticket_tabs",
  title       = "Add Ticket Tabs",
  description = "Add an nvim tab and a shell tab in the worktree of a ticket.",
  args        = { id = "string", repo = "string" },
  run         = function(ctx, args)
    if not valid_id(args.id) then
      error("not a ticket ID like REAL-1234: " .. args.id, 0)
    end
    local needle = args.id:lower()

    local worktrees, err = list_worktrees(args.repo)
    if worktrees == nil then error(err, 0) end

    local matches = {}
    for _, worktree in ipairs(worktrees) do
      local haystack = (worktree.path .. " " .. worktree.branch):lower()
      if haystack:find(needle, 1, true) then
        matches[#matches + 1] = worktree
      end
    end
    if #matches ~= 1 then
      local paths = {}
      for _, worktree in ipairs(matches) do paths[#paths + 1] = worktree.path end
      error(string.format(
        "expected one worktree for %s in %s, found %d: %s",
        args.id, args.repo, #matches, table.concat(paths, ", ")), 0)
    end
    local path = matches[1].path

    local nvim, nvim_err = rex.session.new_window{
      window_label = "nvim",
      layout = rex.layout.block{
        flavor  = SHELL,
        options = { command = { FISH }, cwd = path, initial_input = "nvim\r" },
      },
    }
    if nvim == nil then error(nvim_err, 0) end

    local shell, shell_err = rex.session.new_window{
      window_label = "shell",
      layout = rex.layout.block{
        flavor  = SHELL,
        options = { command = { FISH }, cwd = path },
      },
    }
    if shell == nil then error(shell_err, 0) end

    local review, review_err = rex.session.new_window{
      window_label = "review",
      layout = rex.layout.block{
        flavor  = SHELL,
        options = { command = { FISH }, cwd = path, initial_input = "hunk diff --watch\r" },
      },
    }
    if review == nil then error(review_err, 0) end

    -- The strip is optional. A failure does not stop the ticket session.
    local ticker, ticker_err = add_ticker(find_claude_block(ctx))

    return { worktree = path, ticker = ticker, ticker_error = ticker_err }
  end,
}

-- PR review sessions.
--
-- `review_pr` creates a session for a GitHub pull request. The PR gets its own
-- worktree in REPO/.claude/worktrees/pr-N, so the repo root stays as it is.
-- The session has a `review` window that runs tuicr, a `claude` window that
-- reads the PR and an `nvim` window for files outside the diff. No step here and no step in the Claude prompt submits a review.

-- Return the PR number in `input` as a string, or nil. `input` is a number or a PR URL.
local function parse_pr(input)
  return input:match("^#?(%d+)$") or input:match("/pull/(%d+)")
end

-- Return the PR number in `pr_arg` as a string. Ask the user when `pr_arg` is nil.
-- `confirm` labels the submit row of the prompt. Return nil when the user cancels.
-- Raise an error when the answer is not a PR number or URL.
local function choose_pr(pr_arg, confirm)
  local input = pr_arg
  if input == nil then
    input = rex.ui.input{
      title       = "Pull request",
      placeholder = "2649 or a PR URL",
      confirm     = confirm,
    }
    if input == nil then return nil end
  end
  input = trim(input)
  local number = parse_pr(input)
  if number == nil then
    error("not a PR number or URL: " .. input, 0)
  end
  return number
end

-- The prompt sits inside single quotes in the shell. It holds no quote characters.
local function review_prompt(number)
  return "We are reviewing pull request " .. number .. " using tuicr."
    .. " I read the diff in tuicr. You help me."
    .. " The current directory is a worktree of the PR branch."
    .. " Do not submit a review. Do not post comments to GitHub."
    .. " Do not add, edit or delete comments in tuicr."
    .. " Do not edit files. Do not commit or push."
    .. " Read the PR with `gh pr view " .. number .. "` and `gh pr diff " .. number .. "`."
    .. " Read the changed files and the code around them in the worktree."
    .. " Then reply with a summary of the change."
    .. " Then list the areas to review in depth, ranked by risk."
    .. " For each area, give the file, the line and the reason."
    .. " Do not read my tuicr comments yet."
    .. " tuicr keeps a review session for the PR."
    .. " To find it, run `tuicr review list --repo .` and pick the row with anchor pr/" .. number .. "."
    .. " The slug of the row is gh:OWNER/REPO/pr/" .. number .. "."
    .. " To read my comments, run `tuicr review comments --session SLUG`."
    .. " Do this only when I ask you to."
end

rex.action{
  name        = "review_pr",
  title       = "Start PR Review Session",
  description = "Create a session to review a GitHub PR with tuicr. Make a worktree for the PR.",
  args        = { pr = "string?", repo = "string?", agent = "string?" },
  run         = function(ctx, args)
    local repo = choose_repo(args.repo)
    if repo == nil then return end

    local number = choose_pr(args.pr, "Start review")
    if number == nil then return end

    update_repos(repo, true)

    local label = "pr-" .. number
    local existing = find_session(label)
    if existing ~= nil then
      show_session(ctx, existing)
      return { session_id = existing, created = false }
    end

    local path = repo .. "/.claude/worktrees/" .. label
    local worktrees, list_err = list_worktrees(repo)
    if worktrees == nil then error(list_err, 0) end
    local have_worktree = false
    for _, worktree in ipairs(worktrees) do
      if worktree.path == path then have_worktree = true end
    end

    if not have_worktree then
      local added, add_err = rex.exec({
        "git", "-C", repo, "worktree", "add", "--detach", path, "HEAD",
      })
      if added == nil then error(add_err, 0) end
      if not added.ok then error("git worktree add failed: " .. trim(added.stderr), 0) end

      local checkout, checkout_err = rex.exec({
        "sh", "-c", 'cd "$1" && gh pr checkout "$2"', "sh", path, number,
      })
      if checkout == nil or not checkout.ok then
        rex.exec({ "git", "-C", repo, "worktree", "remove", "--force", path })
        error("gh pr checkout failed: "
          .. trim(checkout and checkout.stderr or tostring(checkout_err)), 0)
      end
    end

    local agent = args.agent or "claude"
    local created, err = rex.call("session.create", {
      label = label,
      initial_windows = {
        {
          window_label = "review",
          layout = rex.layout.block{
            flavor  = SHELL,
            options = {
              command       = { FISH },
              cwd           = path,
              initial_input = "tuicr pr " .. number .. "\r",
            },
          },
        },
        {
          window_label = "claude",
          layout = rex.layout.block{
            flavor  = SHELL,
            options = {
              command       = { FISH },
              cwd           = path,
              initial_input = agent .. " '" .. review_prompt(number) .. "'\r",
            },
          },
        },
        {
          window_label = "nvim",
          layout = rex.layout.block{
            flavor  = SHELL,
            options = { command = { FISH }, cwd = path, initial_input = "nvim\r" },
          },
        },
      },
    })
    if created == nil then error(err, 0) end
    show_session(ctx, created.session_id)
    return { session_id = created.session_id, created = true, worktree = path }
  end,
}

-- Run git in `dir`. Return the rex.exec result, or nil and an error message.
local function git_in(dir, ...)
  return rex.exec({ "git", "-C", dir, ... })
end

-- End a PR review. Remove the worktree and the local branch of the PR. Close the
-- session. The action refuses when the worktree has uncommitted changes or the
-- branch has commits that are not pushed. The action does not touch the tuicr
-- session and does not submit anything.
rex.action{
  name        = "review_pr_done",
  title       = "End PR Review Session",
  description = "Remove the worktree and local branch of a PR review. Close the session.",
  args        = { pr = "string?", repo = "string?", yes = "string?" },
  run         = function(ctx, args)
    local repo = choose_repo(args.repo)
    if repo == nil then return end

    local number = choose_pr(args.pr, "End review")
    if number == nil then return end

    local label = "pr-" .. number
    local path = repo .. "/.claude/worktrees/" .. label
    local worktrees, list_err = list_worktrees(repo)
    if worktrees == nil then error(list_err, 0) end
    local branch = nil
    for _, worktree in ipairs(worktrees) do
      if worktree.path == path then branch = worktree.branch end
    end
    if branch == nil then error("no worktree at " .. path, 0) end

    local status, status_err = git_in(path, "status", "--porcelain")
    if status == nil then error(status_err, 0) end
    if not status.ok then error("git status failed: " .. trim(status.stderr), 0) end
    if trim(status.stdout) ~= "" then
      error("the worktree has uncommitted changes:\n" .. status.stdout, 0)
    end

    if branch ~= "" then
      local ahead, ahead_err = git_in(path, "rev-list", "--count", "@{upstream}..HEAD")
      if ahead == nil then error(ahead_err, 0) end
      if not ahead.ok then
        error("cannot compare " .. branch .. " with its upstream: " .. trim(ahead.stderr), 0)
      end
      if tonumber(trim(ahead.stdout)) ~= 0 then
        error(trim(ahead.stdout) .. " commits on " .. branch .. " are not pushed", 0)
      end
    end

    if args.yes ~= "true" then
      local choice, why = rex.ui.pick{
        title = "End review of PR " .. number,
        items = {
          {
            id       = "remove",
            title    = branch ~= "" and ("Remove the worktree and delete " .. branch)
                                     or "Remove the worktree",
            subtitle = path,
            icon     = "branch",
          },
          { id = "cancel", title = "Cancel" },
        },
      }
      if choice == nil then
        if why == "cancelled" then return end
        error("confirmation prompt failed: " .. tostring(why), 0)
      end
      if choice ~= "remove" then return { cancelled = true } end
    end

    local removed, remove_err = git_in(repo, "worktree", "remove", path)
    if removed == nil then error(remove_err, 0) end
    if not removed.ok then error("git worktree remove failed: " .. trim(removed.stderr), 0) end

    local result = { worktree_removed = path }
    if branch ~= "" then
      local deleted, delete_err = git_in(repo, "branch", "-D", branch)
      if deleted == nil then error(delete_err, 0) end
      if not deleted.ok then
        error("the worktree is removed, but git branch -D failed: " .. trim(deleted.stderr), 0)
      end
      result.branch_deleted = branch
    end

    -- Closing the session ends this action's own windows, so do it last.
    local session_id = find_session(label)
    if session_id ~= nil then
      local _, destroy_err = rex.call("session.destroy", { session_id = session_id })
      if destroy_err ~= nil then
        result.session_error = tostring(destroy_err)
      else
        result.session_closed = label
      end
    end
    return result
  end,
}
