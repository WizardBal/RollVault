-- RollVault standalone identity, slash commands, and one-time ReadyToWorkDB import.

local ADDON, Helper = ...

local function DeepCopy(value)
  if type(value) ~= "table" then return value end
  local out = {}
  for k, v in pairs(value) do
    out[k] = DeepCopy(v)
  end
  return out
end

local function ImportFromReadyToWork(saved)
  local rtw = rawget(_G, "ReadyToWorkDB")
  if type(rtw) ~= "table" then return end
  local imported = false
  if type(rtw.lootRoll) == "table" then
    saved.lootRoll = DeepCopy(rtw.lootRoll)
    saved.lootRoll.enabled = true
    imported = true
  end
  if type(rtw.chars) == "table" then
    saved.chars = type(saved.chars) == "table" and saved.chars or {}
    for charKey, info in pairs(rtw.chars) do
      if type(info) == "table" then
        local dst = {
          name = info.name,
          realm = info.realm,
          faction = info.faction,
          class = info.class,
          className = info.className,
          level = info.level,
          seen = info.seen,
        }
        if type(info.lootRoll) == "table" then
          dst.lootRoll = DeepCopy(info.lootRoll)
          dst.lootRoll.enabled = true
          imported = true
        end
        saved.chars[charKey] = dst
      end
    end
  end
  if type(rtw.positions) == "table" then
    saved.positions = type(saved.positions) == "table" and saved.positions or {}
    for _, posKey in ipairs({ "lootRoll", "lootRollDrawer" }) do
      if type(rtw.positions[posKey]) == "table" then
        saved.positions[posKey] = DeepCopy(rtw.positions[posKey])
        imported = true
      end
    end
  end
  if imported then
    saved.importedFromRTW = "Imported your loot roll settings, rules, and history from ReadyToWork."
  end
end

Helper.APP = {
  id = ADDON,
  title = "RollVault",
  shortCmd = "/rv",
  printColor = "|cfffbbf24",
  icon = "icon_rollvault.png",
  framePrefix = "RollVault",
  bindingPrefix = "ROLLVAULT",
  linkPrefix = "addon:RollVault:roll:",
  savedVar = "RollVaultDB",
  standalone = true,
  defaultPage = "lootRoll",
  showHome = false,
  showUpdates = false,
  legacyBalHelperCheck = false,
  slashKey = "ROLLVAULT",
  slashList = { "/rollvault", "/rv" },
  fallbackCommand = "rolls",
  onDefaultSlash = function()
    if Helper.OpenSettings then
      Helper.OpenSettings("lootRoll")
    end
  end,
  onFirstFreshSaved = ImportFromReadyToWork,
}
