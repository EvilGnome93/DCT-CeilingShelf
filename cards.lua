-- The shop cards of the two shelves: the green picture of the network shelf (the game's picture shows the tray in grey,
-- the shelf is green), and the lock below the unlock level.
local M = {}

local items = require("items")
local level = require("level")

local SHOWN, HIDDEN = 3, 1      -- ESlateVisibility: shown but not clickable, collapsed

-- What the game itself uses on a card (read from the game, 16.12.2026)
local LOCK_ICON = "\u{E8D0}"
local LOCKED_ALPHA = 0.45
local TITLE        = { R = 0.89, G = 0.92, B = 1.00, A = 1 }
local TITLE_LOCKED = { R = 0.24, G = 0.30, B = 0.41, A = 1 }
local ICON_LOCKED  = { R = 0.40, G = 0.49, B = 0.64, A = 1 }
local BACK_LOCKED  = { fill = { R = 0.004, G = 0.014, B = 0.040, A = 0.863 }, line = { R = 0.021, G = 0.080, B = 0.262, A = 0.392 } }

local TINT = { power = { 1, 1, 1 }, network = { 0.25, 1, 0.5 } }   -- multiplied with the grey of the picture

local by_title = {}
for _, item in ipairs(items.LIST) do by_title[item.name] = item end

local abs = math.abs

local function valid(o)
  if o == nil then return false end
  local ok, r = pcall(function() return o:IsValid() end)
  return ok and r == true
end

local function text_colour(text, c) text:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 }) end

local function copy(c) return { R = c.R, G = c.G, B = c.B, A = c.A } end
local function colour_of(text) return copy(text.ColorAndOpacity.SpecifiedColor) end

-- The fill and the edge behind the price line. Written in place, so it is only seen when the text is set after it.
local function write(to, c) to.R, to.G, to.B, to.A = c.R, c.G, c.B, c.A end
local function set_back(chip, back)
  local brush = chip.surface.Background
  write(brush.TintColor.SpecifiedColor, back.fill)
  write(brush.OutlineSettings.Color.SpecifiedColor, back.line)
end
local function back_of(chip)
  local brush = chip.surface.Background
  return { fill = copy(brush.TintColor.SpecifiedColor), line = copy(brush.OutlineSettings.Color.SpecifiedColor) }
end

local function tint(picture, rgb, alpha)
  local c = picture.ColorAndOpacity
  if abs(c.R - rgb[1]) < 0.02 and abs(c.G - rgb[2]) < 0.02 and abs(c.B - rgb[3]) < 0.02 and abs(c.A - alpha) < 0.02 then return end
  picture:SetColorAndOpacity({ R = rgb[1], G = rgb[2], B = rgb[3], A = alpha })
end

local function badge(card, locked)
  if valid(card.LockBadge) then card.LockBadge:SetVisibility(locked and SHOWN or HIDDEN) end
  text_colour(card.TitleText, locked and TITLE_LOCKED or TITLE)
end

-- The small line with the price, which a locked card uses for the level.
local function chip_of(card)
  local row = card.ChipRow
  if not valid(row) or #row.Pool < 1 then return nil end
  local chip = row.Pool[1]
  return valid(chip.Label) and valid(chip.Icon) and valid(chip.surface) and chip or nil
end

local mine = {}                 -- [address of a card] = { price = what the price line was } for the cards of the shelves

local function lock(card, known)
  local chip = chip_of(card)
  if not chip or chip.Label:GetText():ToString() == level.label() then return end   -- done; the game may write it again
  known.price = { shown = level.label(), text = chip.Label:GetText():ToString(), icon = chip.Icon:GetText():ToString(),
    label = colour_of(chip.Label), glyph = colour_of(chip.Icon), back = back_of(chip) }
  set_back(chip, BACK_LOCKED)
  chip.Label:SetText(FText(level.label()))
  chip.Icon:SetText(FText(LOCK_ICON))
  text_colour(chip.Label, TITLE)
  text_colour(chip.Icon, ICON_LOCKED)
  badge(card, true)
end

local function unlock(card, known)
  local price = known.price
  known.price = nil
  badge(card, false)
  local chip = chip_of(card)
  if not chip or chip.Label:GetText():ToString() ~= price.shown then return end   -- the game wrote the price already
  set_back(chip, price.back)
  chip.Label:SetText(FText(price.text))
  chip.Icon:SetText(FText(price.icon))
  text_colour(chip.Label, price.label)
  text_colour(chip.Icon, price.glyph)
end

function M.refresh()
  local locked
  for _, page in pairs(FindAllOf("DCTBuildPageWidget") or {}) do
    if valid(page) and valid(page.Grid) and page:IsVisible() then
      if locked == nil then locked = level.locked() end
      local grid = page.Grid
      for i = 0, grid:GetChildrenCount() - 1 do
        local card = grid:GetChildAt(i)
        if valid(card) and valid(card.TitleText) and valid(card.Picture) then
          local item = by_title[card.TitleText:GetText():ToString()]
          local id = card:GetAddress()
          if item then
            mine[id] = mine[id] or {}
            tint(card.Picture, TINT[item.id], locked and LOCKED_ALPHA or 1)
            if locked then lock(card, mine[id]) elseif mine[id].price then unlock(card, mine[id]) end
          elseif mine[id] then
            -- The game uses the card for another item now: that one gets its own look back.
            local known, theirs = mine[id], card.Data.bLocked
            mine[id] = nil
            tint(card.Picture, { 1, 1, 1 }, theirs and LOCKED_ALPHA or 1)
            if known.price then badge(card, theirs) end
          end
        end
      end
    end
  end
end

return M
