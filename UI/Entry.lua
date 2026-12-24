-- Blizzard Options > AddOns > RollVault panel and key bindings.

local _, Helper = ...
local W = Helper.Widgets

BINDING_HEADER_ROLLVAULT = "RollVault"
BINDING_NAME_ROLLVAULT_SETTINGS = "Open RollVault settings"
BINDING_NAME_ROLLVAULT_UNLOCK = "Unlock frames (move, resize, reset)"
BINDING_NAME_ROLLVAULT_LOOT_NEED = "Loot roll: Need (item #1 in queue)"
BINDING_NAME_ROLLVAULT_LOOT_GREED = "Loot roll: Greed (item #1 in queue)"
BINDING_NAME_ROLLVAULT_LOOT_PASS = "Loot roll: Pass (item #1 in queue)"

function RollVault_Binding(which)
  if not Helper.db then return end
  if which == "settings" then
    if Helper.OpenSettings then Helper.OpenSettings("lootRoll") end
  elseif which == "unlock" then
    if Helper.commands and Helper.commands.unlock then Helper.commands.unlock() end
  elseif type(which) == "string" and which:match("^loot ") and Helper.LootRoll and Helper.LootRoll.RollNext then
    Helper.LootRoll.RollNext(which:sub(6))
  end
end

local category

function Helper.OpenKeyBindings()
  if InCombatLockdown and InCombatLockdown() then
    Helper.Print("Leave combat first to open Blizzard Keybindings (Game Menu > Options > Keybindings > RollVault).")
    return
  end
  local id = Settings and Settings.KEYBINDINGS_CATEGORY_ID
  if id and Settings.OpenToCategory then
    local ok = pcall(Settings.OpenToCategory, id)
    if ok then return end
  end
  Helper.Print("Key bindings: Game Menu > Options > Keybindings > RollVault.")
end

local function BuildPanel()
  local panel = CreateFrame("Frame")
  panel:Hide()
  local icon = W.Icon(panel, W.MEDIA .. "icon_rollvault.png", 36)
  icon:SetPoint("TOPLEFT", 16, -16)
  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -2)
  title:SetText("RollVault " .. Helper.version)
  local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -14)
  text:SetWidth(560)
  text:SetJustifyH("LEFT")
  text:SetText("RollVault upgrades group loot rolls with movable Modern or High-Contrast cards, Auto-Greed/Pass rules, compact chat rolls, a 4-edge dockable Loot Window, and dungeon/raid run history. Open settings below, with /rv or /rollvault, or by clicking the RollVault minimap button.")

  local function CloseOptions()
    if SettingsPanel and SettingsPanel.Close and not (InCombatLockdown and InCombatLockdown()) then
      pcall(SettingsPanel.Close, SettingsPanel)
    end
  end

  local buttons = {
    { "Open RollVault settings", function() CloseOptions(); if Helper.OpenSettings then Helper.OpenSettings("lootRoll") end end },
    { "Unlock frames", function() CloseOptions(); if Helper.commands and Helper.commands.unlock then Helper.commands.unlock() end end },
    { "Key bindings", function() Helper.OpenKeyBindings() end },
  }
  local previous
  for _, info in ipairs(buttons) do
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(200, 26)
    if previous then b:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -8) else b:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -18) end
    b:SetText(info[1])
    b:SetScript("OnClick", info[2])
    previous = b
  end
  return panel
end

Helper.Feature(function()
  if category then return end
  if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
  local ok, made = pcall(function()
    local registered = Settings.RegisterCanvasLayoutCategory(BuildPanel(), "RollVault")
    Settings.RegisterAddOnCategory(registered)
    return registered
  end)
  if ok then category = made end
end)

function Helper.OpenBlizzardEntry()
  if InCombatLockdown and InCombatLockdown() then
    Helper.Print("Leave combat first to open Blizzard Options.")
    return
  end
  if category and category.GetID and Settings.OpenToCategory then
    pcall(Settings.OpenToCategory, category:GetID())
  end
end
