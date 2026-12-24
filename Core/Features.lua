-- RollVault feature registry and declarations (Loot rolls, Minimap button, General).

local _, Helper = ...

Helper.features, Helper.featureOrder = {}, {}

function Helper.Declare(spec)
  assert(type(spec) == "table" and type(spec.key) == "string", "Declare needs a key")
  if not Helper.features[spec.key] then
    Helper.featureOrder[#Helper.featureOrder + 1] = spec.key
  end
  spec.prefs, spec.tips, spec.atomic = spec.prefs or {}, spec.tips or {}, spec.atomic or {}
  spec.options = spec.options or {}
  Helper.features[spec.key] = spec
  return spec
end

local CORE_DEFAULTS = { positions = {}, chars = {} }

function Helper.Defaults()
  local defaults = {}
  for key, value in pairs(CORE_DEFAULTS) do defaults[key] = value end
  for _, key in ipairs(Helper.featureOrder) do
    local spec = Helper.features[key]
    if spec.defaults then defaults[key] = spec.defaults end
    for name, value in pairs(spec.data or {}) do defaults[name] = value end
  end
  return defaults
end

Helper.generalTips = {}
function Helper.Tip(name)
  if name == nil then return nil end
  if Helper.generalTips[name] then return Helper.generalTips[name] end
  for _, key in ipairs(Helper.featureOrder) do
    local spec = Helper.features[key]
    if spec.title == name then return spec.rowTip or spec.description end
    if spec.tips[name] then return spec.tips[name] end
    for _, option in ipairs(spec.options) do
      if option.tip and (option.label == name or option.name == name) then return option.tip end
    end
  end
end

function Helper.Explain(description, text, name, tip)
  tip = tip or Helper.Tip(name or text)
  if tip and description and type(description.SetTooltip) == "function" then
    description:SetTooltip(function(tooltip)
      tooltip:SetText(text, 1, 1, 1)
      tooltip:AddLine(tip, nil, nil, nil, true)
    end)
  end
  return description
end

function Helper.FeatureForCommand(word)
  for _, key in ipairs(Helper.featureOrder) do
    local spec = Helper.features[key]
    if spec.command == word then return key end
    for _, alias in ipairs(spec.aliases or {}) do
      if alias == word then return key end
    end
  end
end

function Helper.FeatureByName(name)
  if type(name) ~= "string" then return nil end
  local wanted = name:lower()
  for _, key in ipairs(Helper.featureOrder) do
    local spec = Helper.features[key]
    if (type(spec.title) == "string" and spec.title:lower() == wanted)
        or (type(spec.oldTitle) == "string" and spec.oldTitle:lower() == wanted)
        or key:lower() == wanted
        or (type(spec.command) == "string" and spec.command:lower() == wanted) then
      return spec
    end
    for _, alias in ipairs(spec.aliases or {}) do
      if type(alias) == "string" and alias:lower() == wanted then return spec end
    end
  end
end

local Declare = Helper.Declare

local function Count(list)
  local n = 0
  for _ in pairs(type(list) == "table" and list or {}) do n = n + 1 end
  return n
end

local function FiniteNum(v, fallback)
  local n = tonumber(v)
  if not n or n ~= n or n == math.huge or n == -math.huge then return fallback end
  return n
end

local function Word(label, word, tip, extra)
  local option = { type = "action", label = label, tip = tip, run = function(_, command) if command then command(word) end end }
  for k, v in pairs(extra or {}) do option[k] = v end
  return option
end

local function NotMuted() return not (Helper.ChatMuted and Helper.ChatMuted()) end
local MUTE_REQ = "General settings: Mute routine chat reports off"

local function LootRollStats(db)
  local h = type(db and db.history) == "table" and db.history or {}
  local runs = type(h.runs) == "table" and h.runs or {}
  local total, won = 0, 0
  if #runs > 0 then
    local runStats = Helper.LootRoll and Helper.LootRoll.RunStats
    for _, run in ipairs(runs) do
      if type(run) == "table" then
        if type(runStats) == "function" then
          local c, w = runStats(run)
          total = total + (c or 0)
          won = won + (w or 0)
        elseif type(run.items) == "table" then
          for _, item in ipairs(run.items) do
            total = total + 1
            if type(item) == "table" and item.winnerIsMe then won = won + 1 end
          end
        elseif run.id ~= nil and run.id == h.runId and type(h.items) == "table" then
          for _, item in ipairs(h.items) do
            total = total + 1
            if type(item) == "table" and item.winnerIsMe then won = won + 1 end
          end
        elseif type(run.itemCount) == "number" then
          total = total + run.itemCount
          won = won + (tonumber(run.wonCount) or 0)
        end
      end
    end
    local latest = (type(h.dungeon) == "string" and h.dungeon ~= "" and h.dungeon)
      or (type(runs[1]) == "table" and type(runs[1].dungeon) == "string" and runs[1].dungeon ~= "" and runs[1].dungeon) or nil
    return latest, #runs, total, won
  end
  local items = type(h.items) == "table" and h.items or {}
  for _, item in ipairs(items) do
    if type(item) == "table" and item.winnerIsMe then won = won + 1 end
  end
  return h.dungeon, #items > 0 and 1 or 0, #items, won
end

local function LootRollRuleCount(db)
  return Count(type(db and db.autoRules) == "table" and db.autoRules or nil)
end

local function LootRollMaxRuns(db)
  local n = tonumber(db and db.maxHistoryRuns) or 10
  if not n or n ~= n then n = 10 end
  return math.max(5, math.min(100, math.floor(n + 0.5)))
end

local function LootRollChips(db)
  local dungeon, runCount, total, won = LootRollStats(db)
  local ruleCount = LootRollRuleCount(db)
  local maxRuns = LootRollMaxRuns(db)
  return {
    { label = "Style", value = db.highContrast and "High contrast" or "Modern", tone = "accent" },
    { label = "Auto rules", value = tostring(ruleCount), tone = ruleCount > 0 and "accent" or "dim" },
    { label = "Latest run", value = dungeon or "None yet", tone = dungeon and "accent" or "dim" },
    { label = "Runs", value = ("%d / %d"):format(runCount, maxRuns), tone = runCount > 0 and "accent" or "dim" },
    { label = "Won / rolled", value = ("%d / %d"):format(won, total), tone = total > 0 and "accent" or "dim" },
  }
end

Declare{
  key = "lootRoll", title = "Loot rolls",
  aliases = { "rolls", "roll", "lootroll", "lootrolls", "rules", "auto rules", "loot window", "window", "drawer", "loot drawer", "history drawer", "world loot" },
  command = "rolls",
  icon = "INV_Misc_Dice_01", group = "Bags & Vendors", section = true, perChar = true, position = "lootRoll",
  frames = { lootRoll = "Loot roll window", lootRollDrawer = "Loot window" },
  frameFilter = function(key, db) return key ~= "lootRollDrawer" or db.historyDrawer == true end,
  description = "Modern loot roll cards anywhere with BoP auto-confirm, Auto-Greed/Pass rules, High-Contrast mode, and configurable run history.",
  rowTip = "Replaces Blizzard's group loot popups anywhere (dungeons, raids, open world) with clean, wide Need / Greed / Pass cards, automatic BoP roll confirmation, per-character Auto-Greed / Auto-Pass item rules, an in-window High-Contrast (Accessibility) toggle, and collapsible dungeon & raid roll history (5-100 runs).",
  -- RollVault is a standalone Loot Rolls addon, so modern roll cards start ON by default.
  defaults = { enabled = true, autoConfirm = true, reportChat = true, compactChat = true, compactChatScope = "general", compactChatHideLooted = true, historyDrawer = false, drawerEdge = "left", drawerOnLoot = "toast", drawerWidth = 420, drawerPinned = false, maxHistoryRuns = 10, autoRules = {}, highContrast = false, clickGrace = true, buttonSize = 48, maxVisible = 3, growDirection = "up", showTimerText = true, keybinds = true, history = {} },
  prefs = { "enabled", "autoConfirm", "reportChat", "compactChat", "compactChatScope", "compactChatHideLooted", "historyDrawer", "drawerEdge", "drawerOnLoot", "drawerWidth", "drawerPinned", "maxHistoryRuns", "autoRules", "highContrast", "clickGrace", "buttonSize", "maxVisible", "growDirection", "showTimerText", "keybinds" },
  context = function()
    return { subTab = Helper.ActiveSubTab and Helper.ActiveSubTab("lootRoll") or "rolls" }
  end,
  status = function(db)
    local dungeon, runCount, total = LootRollStats(db)
    local ruleCount = LootRollRuleCount(db)
    local skin = (db and db.highContrast) and "High contrast" or "Modern"
    local btnSize = math.floor(FiniteNum(db and db.buttonSize, 48))
    return {
      ("%s · %dpx · %d %s"):format(skin, btnSize, ruleCount, ruleCount == 1 and "auto rule" or "auto rules"),
      runCount > 0 and ("%d %s · %d %s"):format(runCount, runCount == 1 and "run" or "runs", total, total == 1 and "roll" or "rolls")
        or (dungeon and (dungeon .. ": 0 rolls") or "No dungeon or raid rolls yet"),
    }
  end,
  statusChips = LootRollChips,
  subTabs = {
    { key = "rolls", label = "Roll Cards & Safety", tone = "gold" },
    { key = "window", label = "Loot Window & Chat", tone = "sky" },
  },
  subTabAction = {
    labelFn = function()
      return Helper.LootRoll and Helper.LootRoll.IsPreviewing and Helper.LootRoll.IsPreviewing() and "Hide preview" or "Preview rolls"
    end,
    style = "warm",
    tip = "Hides Settings and opens live preview rolls with floating controls for High-Contrast mode, button size, visible cards, and stack direction. Click Done or press Escape to return to Settings.",
    run = function(_, command)
      if Helper.LootRoll and Helper.LootRoll.IsPreviewing and Helper.LootRoll.IsPreviewing() then
        Helper.LootRoll.HidePreview()
      elseif Helper.OpenLootRollPreview then
        Helper.OpenLootRollPreview()
      elseif command then
        command("test")
      end
    end,
  },
  tabLayouts = {
    rolls = {
      split = 0.57,
      left = {
        { id = "safety", title = "Roll Safety & Keybinds", kind = "gutter", tone = "gold" },
      },
      right = {
        {
          title = "Rules & History",
          kind = "hub",
          tone = "gold",
          jumpers = function(db)
            local ruleN = LootRollRuleCount(db)
            local _, runCount = LootRollStats(db)
            local maxRuns = LootRollMaxRuns(db)
            return {
              {
                label = "Auto-Greed / Auto-Pass rules",
                badge = tostring(ruleN),
                tone = ruleN > 0 and "gold" or "dim",
                tab = "all",
                tip = "Search, add, flip, or clear per-character Auto-Greed and Auto-Pass rules.",
                run = function()
                  if Helper.LootRoll and Helper.LootRoll.OpenRulesManager then Helper.LootRoll.OpenRulesManager("all") end
                end,
              },
              {
                label = "Saved runs & World history",
                badge = ("%d / %d"):format(runCount, maxRuns),
                tone = runCount > 0 and "sky" or "dim",
                tab = "all",
                tip = "Browse searchable dungeon, raid, and World Loot roll history across all saved runs.",
                run = function()
                  if Helper.LootRoll and Helper.LootRoll.OpenHistoryManager then Helper.LootRoll.OpenHistoryManager("all")
                  elseif Helper.Managers and Helper.Managers.OpenLootHistory then Helper.Managers.OpenLootHistory("all") end
                end,
              },
            }
          end,
        },
        { id = "sizing", title = "Card Style & Sizing", kind = "card", tone = "sky", frames = true, frameKey = "lootRoll" },
      },
    },
    window = {
      split = 0.56,
      left = {
        { id = "drawer", title = "Dockable Loot Window", kind = "gutter", tone = "sky", frames = true, frameKey = "lootRollDrawer", moveStyle = "info" },
      },
      right = {
        { id = "chat", title = "Chat & Run Retention", kind = "gutter", tone = "violet" },
        {
          kind = "tip",
          when = function(db) return db.historyDrawer == true end,
          tipText = "Loot Window is ON — loot rolls are hidden from chat and shown in the Loot Window instead. Turn it off to use compact expandable rolls in chat.",
        },
      },
    },
  },
  options = {
    { type = "toggle", key = "autoConfirm", label = "Auto-confirm Bind on Pickup rolls", cmd = "confirm",
      card = "safety", subTab = "rolls", caution = true,
      hint = "Skips BoP popup on Need & Greed",
      tip = "Automatically accepts Blizzard's Bind on Pickup confirmation popup when you roll Need or Greed so rolls go straight through." },
    { type = "toggle", key = "clickGrace", label = "Accidental-click guard (0.6s)", cmd = "grace",
      card = "safety", subTab = "rolls",
      hint = "Short lock on sudden combat drops",
      tip = "Briefly locks roll buttons for 0.6 seconds when a new roll card appears so a sudden drop cannot be misclicked mid-combat." },
    { type = "toggle", key = "showTimerText", label = "Countdown text", cmd = "timer",
      card = "safety", subTab = "rolls",
      hint = "Seconds remaining beside timer bar",
      tip = "Shows remaining seconds on each roll card alongside the countdown bar." },
    { type = "toggle", key = "keybinds", label = "Enable keybinds", cmd = "keybinds",
      card = "safety", subTab = "rolls",
      hint = "Rolls item #1 in the queue",
      tip = "Lets your Need, Greed and Pass keybinds roll on item #1 in the queue. Turn off to pause keybinds without clearing your keys." },
    { type = "custom", render = "lootRollBinds", card = "safety", subTab = "rolls", label = "Roll keybinds",
      when = function(db) return db.keybinds ~= false end,
      tip = "Click a slot and press a key (or modifier + key) to bind it for item #1 in the queue. Right-click to clear." },
    { type = "toggle", key = "highContrast", label = "High-contrast mode (Accessibility)", cmd = "contrast",
      card = "sizing", subTab = "rolls",
      tip = "Switches roll cards from Modern Obsidian to oversized high-contrast accessibility styling with bold borders and 24-96px button scaling. You can also toggle this directly inside any loot roll card." },
    { type = "slider", key = "buttonSize", label = "Roll button size (px)", cmd = "size",
      card = "sizing", subTab = "rolls", min = 24, max = 96, step = 4,
      tip = "Controls card and button sizing (24-96px) in both Modern and High-Contrast styles. Use Preview rolls to tune live in town." },
    { type = "slider", key = "maxVisible", label = "Visible roll cards", cmd = "max",
      card = "sizing", subTab = "rolls", min = 1, max = 6, step = 1,
      tip = "How many roll cards stack on screen at once. Extra simultaneous drops wait in a queue with a '+N more waiting' banner." },
    { type = "choice", key = "growDirection", label = "Stack direction", cmd = "grow",
      card = "sizing", subTab = "rolls", columns = 2,
      choices = { { "up", "Upward" }, { "down", "Downward" } },
      tip = "Which way additional simultaneous roll cards stack from the anchor." },
    Word("Reset position", "reset", "Puts the loot roll window back where it started.",
      { name = "Reset loot roll position", card = "sizing", subTab = "rolls" }),

    { type = "toggle", key = "historyDrawer", label = "Enable dockable Loot Window",
      card = "drawer", subTab = "window",
      hint = "Silences roll spam from chat · right-click tab to flip",
      tip = "Shows a compact collapsible, searchable Loot Window docked to any screen edge and silences loot rolls from chat (turn off to use compact expandable rolls with hover in chat)." },
    { type = "choice", key = "drawerEdge", label = "Window dock edge", cmd = "window",
      card = "drawer", subTab = "window", columns = 4,
      choices = { { "left", "Left" }, { "right", "Right" }, { "top", "Top" }, { "bottom", "Bottom" } },
      when = function(db) return db.historyDrawer == true end,
      tip = "Screen edge where the Loot window handle docks and which direction it expands. You can also right-click the handle at any time to flip or switch edges." },
    { type = "choice", key = "drawerOnLoot", label = "On new loot",
      card = "drawer", subTab = "window", columns = 3,
      choices = { { "toast", "Ghost toast" }, { "expand", "Full window" }, { "badge", "Badge only" } },
      when = function(db) return db.historyDrawer == true end,
      tip = "Ghost toast peeks translucent notification cards for the 1-3 drops that just resolved and fades them out after 5s. Full window slides open the full Loot window. Badge only stays tucked with a NEW indicator." },
    { type = "choice", key = "drawerWidth", label = "Window width & columns",
      card = "drawer", subTab = "window", columns = 3,
      choices = { { 360, "1 col (360)" }, { 420, "2 cols (420)" }, { 540, "3 cols (540)" } },
      when = function(db) return db.historyDrawer == true end,
      tip = "Controls Loot window width and Auto-Columnar density (1, 2, or 3 roll columns)." },
    { type = "action", label = "Preview toast", card = "drawer", subTab = "window", noEdit = true,
      when = function(db) return db.historyDrawer == true end,
      tip = "Tucks the Loot window and shows 2 sample translucent ghost roll notifications so you can see how they appear and fade out.",
      run = function()
        if Helper.LootRollDrawer and Helper.LootRollDrawer.TestGhostToast then
          Helper.LootRollDrawer.TestGhostToast()
        end
      end },
    { type = "toggle", key = "compactChat", label = "Compact loot rolls in chat", cmd = "compact",
      card = "chat", subTab = "window",
      hint = "Active when Loot Window is off",
      tip = "Used whenever the Loot window is off: replaces multi-line roll spam in chat with one summary line showing the winner's roll vs yours, plus a clickable [+ N] link to expand or collapse everyone's rolls in place." },
    { type = "choice", key = "compactChatScope", label = "Compact chat tabs", cmd = "compactscope",
      card = "chat", subTab = "window", columns = 2,
      choices = { { "general", "General only" }, { "all", "All tabs" } },
      when = function(db) return db.compactChat ~= false or db.historyDrawer == true end,
      tip = "General only compacts (or silences when the Loot window is on) your main General chat tab while leaving any dedicated Loot tab untouched. All tabs applies to every chat window that displays Loot messages." },
    { type = "toggle", key = "compactChatHideLooted", label = "Hide duplicate loot line after win", cmd = "compactloot",
      card = "chat", subTab = "window",
      hint = "Keeps regular non-roll loot visible",
      tip = "Hides the immediate follow-up 'X receives loot: [Item]' line right after a won roll. Regular non-roll loot (cloth, coins, quest drops) is always shown." },
    { type = "toggle", key = "reportChat", label = "Report auto-rolls in chat", cmd = "chat",
      card = "chat", subTab = "window",
      hint = "One short line on Auto-Greed or Auto-Pass",
      requires = MUTE_REQ, enabled = NotMuted,
      tip = "Prints one short chat line when an item on your Auto-roll rules list is automatically Greeded or Passed." },
    { type = "slider", key = "maxHistoryRuns", label = "Saved runs to keep", cmd = "history",
      card = "chat", subTab = "window", min = 5, max = 100, step = 5,
      tip = "How many dungeon and raid runs to keep in history (5-100, default 10). Lowering the limit trims older runs only as new runs are recorded." },
  },
  apply = function(changed)
    if Helper.LootRoll and Helper.LootRoll.Apply then Helper.LootRoll.Apply(changed) end
    if Helper.LootRollDrawer and Helper.LootRollDrawer.Apply then Helper.LootRollDrawer.Apply(changed) end
  end,
}

Declare{
  key = "minimap", title = "Minimap button", command = "minimap",
  defaults = { enabled = true, locked = false, angle = 245 },
  prefs = { "enabled", "locked", "angle" },
  noReset = { angle = true },
  apply = function()
    if Helper.RefreshMinimapButton then Helper.RefreshMinimapButton() end
  end,
}

Declare{
  key = "general", title = "General settings", oldTitle = "General",
  icon = "INV_Misc_Gear_01", section = true,
  description = "Minimap button, moving frames, key bindings, chat reports and character copies.",
  defaults = { hints = {}, quietChat = false },
  prefs = { "quietChat" },
  status = function()
    local count = 0
    for _ in pairs(Helper.Frames and Helper.Frames.Movable() or {}) do count = count + 1 end
    return { ("%d movable frames"):format(count), "Key bindings under Options > Keybindings > RollVault" }
  end,
  statusChips = function()
    local count = 0
    for _ in pairs(Helper.Frames and Helper.Frames.Movable() or {}) do count = count + 1 end
    return { { label = "Movable frames", value = tostring(count), tone = "accent" } }
  end,
  layout = {
    split = 0.55,
    left = {
      { id = "controls", title = "Global Controls", kind = "gutter", tone = "gold" },
    },
    right = {
      {
        title = "Character Settings",
        kind = "hub",
        tone = "sky",
        intro = "Copy per-character Loot roll settings and Auto-Greed/Pass rules from another character on this account, or clean up old characters.",
        jumpers = function()
          local list = Helper.Characters and Helper.Characters.List and Helper.Characters.List() or {}
          local total = #list
          local realmName = type(GetRealmName) == "function" and GetRealmName() or nil
          local sameRealm = 0
          if realmName then
            for _, entry in ipairs(list) do
              if entry.realm == realmName then sameRealm = sameRealm + 1 end
            end
          end
          local openMgr = function(tab)
            if Helper.Characters and Helper.Characters.OpenManager then Helper.Characters.OpenManager(tab)
            elseif Helper.Managers and Helper.Managers.OpenCharacters then Helper.Managers.OpenCharacters(tab) end
          end
          local out = {
            {
              label = "Copy or clean up characters",
              badge = tostring(total),
              tone = total > 0 and "sky" or "dim",
              tab = "all",
              tip = "Opens the searchable Characters Copy & Cleanup Manager.",
              run = function() openMgr("all") end,
            },
          }
          if sameRealm > 0 then
            out[#out + 1] = {
              label = "Same realm characters",
              badge = tostring(sameRealm),
              tone = "emerald",
              tab = "realm",
              tip = "Filter directly to other characters on your current realm.",
              run = function() openMgr("realm") end,
            }
          end
          return out
        end,
      },
      {
        kind = "tip",
        tipText = "Move frames outlines every RollVault frame so you can drag to move, scroll to resize, or right-click to reset. Alt-drag moves and Alt-scroll resizes anytime.",
      },
    },
  },
  options = {
    { type = "toggle", key = "enabled", feature = "minimap", label = "Show minimap button", card = "controls",
      hint = "Quick-access orb around your minimap (works with Minimap Fan)",
      tip = "Shows the RollVault minimap orb for one-click access to Settings, the Loot Window, and roll history." },
    { type = "toggle", key = "locked", feature = "minimap", label = "Lock minimap button", card = "controls",
      sub = true, requires = "Show minimap button",
      when = function() return Helper.db and Helper.db.minimap and Helper.db.minimap.enabled == true end,
      tip = "Stops the minimap button from being dragged around the minimap." },
    { type = "toggle", key = "quietChat", label = "Mute routine chat reports", card = "controls", caution = true,
      hint = "Silences routine summaries at once",
      tip = "Silences automatic chat summaries from RollVault. Slash command replies and warnings still print." },
    { type = "action", label = "Move frames", card = "controls",
      tip = "Outlines every RollVault frame so you can drag to move, scroll to resize, or right-click to reset.",
      run = function()
        if Helper.OpenMoveFrames then Helper.OpenMoveFrames() elseif Helper.commands.unlock then Helper.commands.unlock() end
      end },
    { type = "action", label = "Key bindings", card = "controls",
      tip = "Opens the game's key bindings, where RollVault's are under RollVault.",
      run = function() if Helper.OpenKeyBindings then Helper.OpenKeyBindings() end end },
    { type = "action", label = "Reset positions", card = "controls", danger = true,
      tip = "Resets every RollVault frame back to its default position and scale.",
      run = function() Helper.ResetPositions() end },
  },
}
