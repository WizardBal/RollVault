-- Pooled searchable manager screens for RollVault (Loot roll history, Characters).

local _, Helper = ...
local Manager = Helper.Manager
if not Manager then return end

local Managers = {}
Helper.Managers = Managers

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function Strip(text) return Manager.StripFormatting(text) end

local function Plain(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function ItemIcon(itemID, fallback)
  if itemID and C_Item and C_Item.GetItemIconByID then
    local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
    if ok and Plain(tex) then return tex end
  end
  return fallback or FALLBACK_ICON
end

local function StoreEdit(feature, label, fn, opts)
  if Helper.Store and Helper.Store.Edit then
    return Helper.Store.Edit(feature, label, fn, opts)
  end
  return fn()
end

-- #1 Loot Roll History Manager ----------------------------------------------------------------------------

local function LootRunsList()
  local lr = Helper.LootRoll
  local history = (lr and lr.History and lr.History()) or (Helper.db and Helper.db.lootRoll and Helper.db.lootRoll.history) or {}
  local srcRuns = (lr and lr.Runs and lr.Runs()) or (type(history.runs) == "table" and history.runs) or {}
  local runs = {}
  for i = 1, #srcRuns do runs[i] = srcRuns[i] end
  if #runs == 0 and type(history.items) == "table" and #history.items > 0 then
    runs[1] = { id = history.runId or "current", dungeon = history.dungeon or "Dungeon", startedAt = history.startedAt, items = history.items }
  end
  local worldItems = (lr and lr.WorldHistory and lr.WorldHistory()) or (type(history.world) == "table" and history.world) or nil
  if type(worldItems) == "table" and #worldItems > 0 then
    runs[#runs + 1] = { id = "world", dungeon = "World Loot", isWorld = true, items = worldItems }
  end
  return runs
end

local function SetLootAutoRule(rec, rule)
  local lr = Helper.LootRoll
  if not (rec and rec.itemID and lr and lr.SetAutoRule) then return end
  local label = (rule == "greed" and "Always Greed item")
    or (rule == "pass" and "Always Pass item")
    or "Clear auto-roll rule"
  StoreEdit("lootRoll", label, function()
    lr.SetAutoRule(rec.itemID, rule, rec.link or rec.name)
  end)
  if lr.RefreshRulesManager then lr.RefreshRulesManager() end
  if Helper.RefreshSettings then Helper.RefreshSettings("Loot rolls") end
end

local function CycleLootAutoRule(rec)
  local lr = Helper.LootRoll
  if not (rec and rec.itemID and lr and lr.SetAutoRule) then return end
  local cur = lr.GetAutoRule and lr.GetAutoRule(rec.itemID) or nil
  local nxt = (cur == nil and "greed") or (cur == "greed" and "pass") or nil
  SetLootAutoRule(rec, nxt)
end

local function LootRunItemCount(run)
  if type(run) ~= "table" then return 0 end
  local lr = Helper.LootRoll
  if lr and type(lr.RunStats) == "function" and not run.isWorld then
    local c = lr.RunStats(run)
    if type(c) == "number" then return c end
  end
  if type(run.items) == "table" then return #run.items end
  return tonumber(run.itemCount) or 0
end

local function ResolveSelectedRunIdx(mgr, runs)
  if mgr.state.runId ~= nil then
    for i = 1, #runs do
      if runs[i] and runs[i].id == mgr.state.runId then
        mgr.state.runIdx = i
        return i
      end
    end
    mgr.state.runId = nil
    mgr.state.runIdx = nil
    return nil
  end
  if mgr.state.runIdx and runs[mgr.state.runIdx] then
    mgr.state.runId = runs[mgr.state.runIdx].id
    return mgr.state.runIdx
  end
  mgr.state.runIdx = nil
  return nil
end

local lootHistoryMgr = Manager.Create({
  frameName = "RollVaultLootHistoryWindow",
  icon = "INV_Misc_Dice_01",
  title = "Loot roll history",
  width = 680,
  metaWidth = 175,
  searchPlaceholder = "Search item, dungeon, winner, or roller...",
  defaultFilter = "all",
  filters = {
    { key = "all", label = "All", width = 68 },
    { key = "won", label = "Won", width = 72 },
    { key = "need", label = "My Need", width = 88 },
    { key = "auto", label = "Auto", width = 72 },
  },
  barMode = "actions",
  barHint = "Click Rule to choose Auto-Greed / Auto-Pass (or right-click a row to cycle)",
  barButtons = {
    {
      key = "runCycle",
      label = "Run: All runs",
      width = 190,
      dropdown = true,
      labelFn = function(mgr)
        local runs = LootRunsList()
        local idx = ResolveSelectedRunIdx(mgr, runs)
        if idx and runs[idx] then
          local name = tostring(runs[idx].dungeon or ("Run #" .. idx))
          if #name > 18 then name = name:sub(1, 17) .. ".." end
          return "Run: " .. name
        end
        return ("Run: All (%d)"):format(#runs)
      end,
      isActive = function(mgr) return mgr.state.runId ~= nil or mgr.state.runIdx ~= nil end,
      getMenu = function(mgr)
        local runs = LootRunsList()
        local activeIdx = ResolveSelectedRunIdx(mgr, runs)
        local totalRolls = 0
        local worldIdx, worldCount = nil, 0
        for i = 1, #runs do
          local c = LootRunItemCount(runs[i])
          totalRolls = totalRolls + c
          if runs[i] and runs[i].isWorld then
            worldIdx, worldCount = i, c
          end
        end

        local items = {}
        items[#items + 1] = {
          label = "All runs",
          meta = ("%d %s"):format(totalRolls, totalRolls == 1 and "roll" or "rolls"),
          selected = activeIdx == nil,
          onSelect = function()
            mgr.state.runId = nil
            mgr.state.runIdx = nil
            mgr.page = 1
          end,
        }
        if worldIdx then
          items[#items + 1] = {
            label = "World Loot",
            meta = ("%d %s"):format(worldCount, worldCount == 1 and "roll" or "rolls"),
            selected = activeIdx == worldIdx,
            onSelect = function()
              mgr.state.runId = "world"
              mgr.state.runIdx = worldIdx
              mgr.page = 1
            end,
          }
        end

        local hasDungeon = false
        for i = 1, #runs do
          if runs[i] and not runs[i].isWorld then hasDungeon = true; break end
        end
        if hasDungeon then
          items[#items + 1] = { divider = true }
          for i = 1, #runs do
            local run = runs[i]
            if run and not run.isWorld then
              local count = LootRunItemCount(run)
              local dName = tostring(run.dungeon or ("Run #" .. i))
              local ts = (type(run.startedAt) == "number" and type(date) == "function")
                and date("%b %d %H:%M", run.startedAt) or nil
              local meta = ts and ("%d · %s"):format(count, ts) or ("%d %s"):format(count, count == 1 and "roll" or "rolls")
              local rId, rIdx = run.id, i
              items[#items + 1] = {
                label = dName,
                meta = meta,
                selected = activeIdx == rIdx,
                onSelect = function()
                  mgr.state.runId = rId
                  mgr.state.runIdx = rIdx
                  mgr.page = 1
                end,
              }
            end
          end
        end

        return {
          title = ("Select run (%d saved)"):format(#runs),
          width = 290,
          items = items,
        }
      end,
    },
    {
      key = "rules",
      label = "Auto-rules...",
      width = 104,
      onClick = function()
        if Helper.LootRoll and Helper.LootRoll.OpenRulesManager then
          Helper.LootRoll.OpenRulesManager()
        end
      end,
    },
  },
  onOpen = function(mgr)
    mgr.state.runId = nil
    mgr.state.runIdx = nil
  end,
  getData = function(mgr)
    local lr = Helper.LootRoll
    local runs = LootRunsList()
    local selectedIdx = ResolveSelectedRunIdx(mgr, runs)

    local items = {}
    local wonCount, needCount, autoCount = 0, 0, 0
    local startR = selectedIdx or 1
    local endR = selectedIdx or #runs

    for rIdx = startR, endR do
      local run = runs[rIdx]
      local runItems = type(run) == "table"
        and ((lr and lr.RunItems and lr.RunItems(run)) or (type(run.items) == "table" and run.items) or nil)
        or nil
      if type(runItems) == "table" then
        local dungeon = run.dungeon or "Dungeon"
        for i = #runItems, 1, -1 do
          local item = runItems[i]
          if type(item) == "table" then
            local display = item.link or item.name or ("Item #" .. tostring(item.itemID or "?"))
            local plain = Strip(display)
            local rollers = {}
            if type(item.rolls) == "table" then
              for _, r in ipairs(item.rolls) do
                if type(r) == "table" and type(r.name) == "string" then rollers[#rollers + 1] = r.name end
              end
            end
            local won = item.winnerIsMe == true
            local isNeed = item.myChoice == "need"
            local isAuto = (item.autoRolled == "greed" or item.autoRolled == "pass")
            if won then wonCount = wonCount + 1 end
            if isNeed then needCount = needCount + 1 end
            if isAuto then autoCount = autoCount + 1 end

            local outcome, metaColor
            if item.allPassed then
              outcome = "All passed"
              metaColor = { 0.56, 0.60, 0.68, 1 }
            elseif item.directLoot or item.winnerChoice == "loot" then
              local who = item.winnerIsMe and "You" or tostring(item.winner or "Player")
              outcome = ("Looted: %s"):format(who)
              metaColor = item.winnerIsMe and { 0.28, 0.90, 0.64, 1 } or { 0.48, 0.77, 1.0, 1 }
            elseif item.winner then
              local who = item.winnerIsMe and "You" or tostring(item.winner)
              outcome = (type(item.winnerRoll) == "number" and item.winnerRoll > 0)
                and ("Won: %s (%d)"):format(who, item.winnerRoll)
                or ("Won: %s"):format(who)
              metaColor = item.winnerIsMe and { 0.28, 0.90, 0.64, 1 } or { 0.86, 0.89, 0.94, 1 }
            else
              outcome = "Pending..."
              metaColor = { 0.66, 0.72, 0.80, 1 }
            end

            local rule = (item.itemID and lr and lr.GetAutoRule) and lr.GetAutoRule(item.itemID) or nil
            local ruleLbl = (rule == "greed" and "Greed") or (rule == "pass" and "Pass") or "Rule"
            local locLabel = (run.isWorld and type(item.zone) == "string" and item.zone ~= "")
              and ("World Loot · " .. item.zone)
              or dungeon
            local labelText = display
            if (item.count or 1) > 1 then labelText = labelText .. " x" .. tostring(item.count) end
            if (not mgr.state.runIdx and #runs > 1) or (run.isWorld and type(item.zone) == "string" and item.zone ~= "") then
              labelText = labelText .. "  |cff7f8a98" .. locLabel .. "|r"
            end

            local rec = {
              itemID = item.itemID,
              link = item.link,
              name = item.name or plain,
              label = labelText,
              icon = item.icon or ItemIcon(item.itemID),
              dungeon = locLabel,
              rolls = item.rolls,
              winner = item.winner,
              winnerIsMe = won,
              myChoice = item.myChoice,
              autoRolled = item.autoRolled,
              rule = rule,
              meta = outcome,
              metaColor = metaColor,
              search = (plain .. " " .. locLabel .. " " .. tostring(item.winner or "") .. " " .. table.concat(rollers, " ") .. " " .. tostring(item.itemID or "")):lower(),
            }
            if item.itemID and lr and lr.SetAutoRule then
              rec.actions = {
                {
                  label = ruleLbl,
                  width = 74,
                  dropdown = true,
                  primary = rule == "greed",
                  danger = rule == "pass",
                  getMenu = function(r)
                    local cur = (r.itemID and lr and lr.GetAutoRule) and lr.GetAutoRule(r.itemID) or nil
                    return {
                      title = "Auto-roll rule",
                      width = 212,
                      items = {
                        {
                          label = "Ask every time",
                          meta = "No rule",
                          selected = cur == nil,
                          onSelect = function() SetLootAutoRule(r, nil) end,
                        },
                        {
                          label = "Always Greed",
                          color = { 1.0, 0.86, 0.36, 1 },
                          selected = cur == "greed",
                          onSelect = function() SetLootAutoRule(r, "greed") end,
                        },
                        {
                          label = "Always Pass",
                          color = { 0.98, 0.46, 0.48, 1 },
                          selected = cur == "pass",
                          onSelect = function() SetLootAutoRule(r, "pass") end,
                        },
                      },
                    }
                  end,
                },
              }
            end
            items[#items + 1] = rec
          end
        end
      end
    end

    local dungeonRunCount, hasWorld = 0, false
    for _, run in ipairs(runs) do
      if type(run) == "table" then
        if run.isWorld then hasWorld = true else dungeonRunCount = dungeonRunCount + 1 end
      end
    end

    local maxRuns = (lr and lr.MaxHistoryRuns and lr.MaxHistoryRuns())
      or (Helper.db and Helper.db.lootRoll and tonumber(Helper.db.lootRoll.maxHistoryRuns)) or 10
    maxRuns = math.max(5, math.min(100, math.floor(maxRuns + 0.5)))

    return {
      title = ("Loot roll history (%d %s)"):format(#items, #items == 1 and "roll" or "rolls"),
      subtitle = hasWorld
        and ("Showing %d of %d dungeon/raid runs + World Loot. Right-click any item to cycle Auto-Greed / Auto-Pass."):format(dungeonRunCount, maxRuns)
        or ("Showing %d of %d saved dungeon/raid runs. Right-click any item to cycle Auto-Greed / Auto-Pass."):format(dungeonRunCount, maxRuns),
      items = items,
      counts = { all = #items, won = wonCount, need = needCount, auto = autoCount },
      showClear = true,
      canClear = #runs > 0,
      clearLabel = "Clear history",
      emptyText = #runs == 0
        and "No dungeon, raid, or world loot rolls recorded yet."
        or "No loot rolls match this filter or search.",
    }
  end,
  matchesFilter = function(rec, filter)
    if filter == "won" then return rec.winnerIsMe == true end
    if filter == "need" then return rec.myChoice == "need" end
    if filter == "auto" then return rec.autoRolled == "greed" or rec.autoRolled == "pass" end
    return true
  end,
  onRowRightClick = function(rec) CycleLootAutoRule(rec) end,
  onRowClick = function(rec)
    if type(rec.link) == "string" and type(HandleModifiedItemClick) == "function" then
      pcall(HandleModifiedItemClick, rec.link)
    end
  end,
  onTooltip = function(tip, rec)
    local shown = false
    if type(rec.link) == "string" and type(tip.SetHyperlink) == "function" then
      shown = pcall(tip.SetHyperlink, tip, rec.link)
    end
    if not shown then tip:SetText(rec.name or "Item", 1, 1, 1) end
    if rec.dungeon then tip:AddLine("Run: " .. rec.dungeon, 0.72, 0.78, 0.86) end
    if type(rec.rolls) == "table" and #rec.rolls > 0 then
      tip:AddLine(" ")
      tip:AddLine("Party rolls:", 0.22, 0.84, 0.62)
      for _, r in ipairs(rec.rolls) do
        if type(r) == "table" and type(r.name) == "string" then
          local tag = (r.choice == "need" and "Need") or (r.choice == "greed" and "Greed")
            or (r.choice == "pass" and "Pass") or (r.choice == "autopass" and "Auto-pass") or "Rolled"
          local who = r.isMe and "You" or r.name
          local right = (type(r.roll) == "number" and r.roll > 0) and ("%s (%d)"):format(tag, r.roll) or tag
          tip:AddDoubleLine(who, right, 0.92, 0.94, 0.96, 1, 0.88, 0.45)
        end
      end
    end
    if rec.itemID then
      tip:AddLine(" ")
      if rec.rule == "greed" then tip:AddLine("Auto-roll rule: Always Greed", 1.0, 0.84, 0.28)
      elseif rec.rule == "pass" then tip:AddLine("Auto-roll rule: Always Pass", 0.96, 0.42, 0.44) end
      tip:AddLine("Right-click: cycle Auto-Greed / Auto-Pass rule", 0.66, 0.72, 0.80)
    end
  end,
  onClear = function()
    if Helper.LootRoll and Helper.LootRoll.ClearHistory then
      Helper.LootRoll.ClearHistory()
    elseif Helper.db and Helper.db.lootRoll then
      Helper.db.lootRoll.history = { items = {}, runs = {} }
    end
    if Helper.RefreshSettings then Helper.RefreshSettings("Loot rolls") end
  end,
})

Managers.OpenLootHistory = function(tab, search) return lootHistoryMgr:Open(tab, search) end
if Helper.LootRoll then Helper.LootRoll.OpenHistoryManager = Managers.OpenLootHistory end

-- #2 Characters Copy & Cleanup Manager --------------------------------------------------------------------

local CHAR_TOGGLES = {
  { key = "lootRoll", label = "Loot rolls", width = 96 },
}

local function SelectedCharFeatures(mgr)
  local sel = mgr.state.selected
  if type(sel) ~= "table" then
    sel = { lootRoll = true }
    mgr.state.selected = sel
  end
  local out = {}
  for _, t in ipairs(CHAR_TOGGLES) do
    if sel[t.key] then out[#out + 1] = t.key end
  end
  return out, sel
end

local charactersMgr = Manager.Create({
  frameName = "RollVaultCharactersWindow",
  icon = "INV_Misc_Gear_01",
  title = "Character settings copy & cleanup",
  width = 640,
  metaWidth = 158,
  searchPlaceholder = "Search character name, realm, or class...",
  defaultFilter = "all",
  filters = {
    { key = "all", label = "All", width = 68 },
    { key = "realm", label = "Same realm", width = 102 },
    { key = "class", label = "Same class", width = 102 },
  },
  barMode = "toggles",
  toggles = CHAR_TOGGLES,
  isToggleOn = function(mgr, key)
    local _, sel = SelectedCharFeatures(mgr)
    return sel[key] == true
  end,
  onToggle = function(mgr, key)
    local _, sel = SelectedCharFeatures(mgr)
    sel[key] = not sel[key]
    mgr.state.confirmDeleteKey = nil
  end,
  onOpen = function(mgr)
    mgr.state.selected = { lootRoll = true }
    mgr.state.confirmDeleteKey = nil
  end,
  onRowRightClick = function() end,
  getData = function(mgr)
    local selectedList = SelectedCharFeatures(mgr)
    local others = (Helper.Characters and Helper.Characters.List and Helper.Characters.List()) or {}
    local curChar
    if Helper.Characters and Helper.Characters.Current then
      local _, rec = Helper.Characters.Current()
      curChar = rec
    end
    local curRealm = curChar and curChar.realm or (type(GetRealmName) == "function" and Plain(GetRealmName())) or ""
    local curClass = curChar and curChar.class or (type(UnitClass) == "function" and Plain(select(2, UnitClass("player")))) or ""

    local realmCount, classCount = 0, 0
    local rows = {}
    for _, info in ipairs(others) do
      local sameRealm = curRealm ~= "" and info.realm == curRealm
      local sameClass = curClass ~= "" and info.class == curClass
      if sameRealm then realmCount = realmCount + 1 end
      if sameClass then classCount = classCount + 1 end
      local cKey = info.key
      local confirming = mgr.state.confirmDeleteKey == cKey
      local lvlText = info.level and ("Lv " .. tostring(info.level)) or nil
      local metaParts = {}
      if lvlText then metaParts[#metaParts + 1] = lvlText end
      if info.class then metaParts[#metaParts + 1] = info.class end
      if info.realm then metaParts[#metaParts + 1] = info.realm end

      rows[#rows + 1] = {
        key = cKey,
        label = info.name or info.label or cKey,
        sortName = Strip(info.name or info.label or cKey),
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        sameRealm = sameRealm,
        sameClass = sameClass,
        meta = table.concat(metaParts, " · "),
        metaColor = { 0.76, 0.82, 0.90, 1 },
        search = (tostring(info.label or "") .. " " .. tostring(info.name or "") .. " " .. tostring(info.realm or "") .. " " .. tostring(info.class or "")):lower(),
        actions = {
          {
            label = "Copy",
            width = 58,
            primary = true,
            enabled = #selectedList > 0,
            onClick = function()
              mgr.state.confirmDeleteKey = nil
              if Helper.Characters and Helper.Characters.CopySelected then
                Helper.Characters.CopySelected(cKey, selectedList)
              end
              if Helper.RefreshSettings then Helper.RefreshSettings("General") end
            end,
          },
          {
            label = confirming and "Confirm?" or "Delete",
            width = 72,
            danger = true,
            onClick = function()
              if mgr.state.confirmDeleteKey ~= cKey then
                mgr.state.confirmDeleteKey = cKey
                return
              end
              mgr.state.confirmDeleteKey = nil
              if Helper.Characters and Helper.Characters.Delete then
                Helper.Characters.Delete(cKey)
              end
              if Helper.RefreshSettings then Helper.RefreshSettings("General") end
            end,
          },
        },
      }
    end

    return {
      title = ("Characters (%d other%s)"):format(#rows, #rows == 1 and "" or "s"),
      subtitle = "Copy per-character Loot rolls settings and Auto-Greed/Pass rules, or clean up deleted alts.",
      items = rows,
      counts = { all = #rows, realm = realmCount, class = classCount },
      emptyText = "Log in on another character on this account to copy settings or clean up old characters.",
    }
  end,
  matchesFilter = function(rec, filter)
    if filter == "realm" then return rec.sameRealm == true end
    if filter == "class" then return rec.sameClass == true end
    return true
  end,
  onTooltip = function(tip, rec)
    tip:SetText(rec.label or "Character", 1, 1, 1)
    if rec.meta and rec.meta ~= "" then tip:AddLine(rec.meta, 0.74, 0.80, 0.88) end
    tip:AddLine("Click Copy to import Loot rolls settings with one Undo step. Click Delete twice to remove saved data.", 0.66, 0.72, 0.80, true)
  end,
})

Managers.OpenCharacters = function(tab, search) return charactersMgr:Open(tab, search) end
if Helper.Characters then Helper.Characters.OpenManager = Managers.OpenCharacters end
