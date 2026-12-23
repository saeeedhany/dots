local keys = {
  ["ض"] = "q", ["ص"] = "w", ["ث"] = "e", ["ق"] = "r", ["ف"] = "t", ["غ"] = "y", ["ع"] = "u", ["ه"] = "i", ["خ"] = "o", ["ح"] = "p",
  ["ج"] = "[", ["د"] = "]", ["ش"] = "a", ["س"] = "s", ["ي"] = "d", ["ب"] = "f", ["ل"] = "g", ["ا"] = "h", ["ت"] = "j", ["ن"] = "k",
  ["م"] = "l", ["ك"] = ";", ["ط"] = "'", ["ئ"] = "z", ["ء"] = "x", ["ؤ"] = "c", ["ر"] = "v", ["ﻻ"] = "b", ["ى"] = "n", ["ة"] = "m",
  ["و"] = ",", ["ز"] = ".", ["ظ"] = "/", ["ذ"] = "`", ["َ"] = "Q", ["ً"] = "W", ["ُ"] = "E", ["ٌ"] = "R", ["ﻹ"] = "T", ["إ"] = "Y",
  ["÷"] = "I", ["×"] = "O", ["؛"] = "P", ["ِ"] = "A", ["ٍ"] = "S", ["ﻷ"] = "G", ["أ"] = "H", ["ـ"] = "J", ["،"] = "K", ["ْ"] = "X",
  ["ﻵ"] = "B", ["آ"] = "N", ["؟"] = "?", ["ّ"] = "~",
}

local map = {}
for arabic, latin in pairs(keys) do
  map[#map + 1] = arabic .. latin:gsub("[;,]", "\\%0")
end
vim.opt.langmap = table.concat(map, ",")

local pressed = ""
vim.on_key(function(_, typed)
  if typed and typed ~= "" then
    pressed = typed
  end
end, vim.api.nvim_create_namespace("arabic_keys"))

local function arabic()
  return pressed:find("[\194-\244]") ~= nil
end

for pair, latin in pairs({ gh = "b", gH = "G", gY = "T" }) do
  vim.keymap.set({ "n", "x" }, pair, function()
    local count = vim.v.count > 0 and vim.v.count or ""
    vim.api.nvim_feedkeys(count .. (arabic() and latin or pair), "n", false)
  end)
end

for pair, motion in pairs({ gh = "%sb", gH = "V%sG" }) do
  vim.keymap.set("o", pair, function()
    if arabic() then
      vim.cmd.normal({ motion:format(vim.v.count > 0 and vim.v.count or ""), bang = true })
    end
  end)
end

local function spelled(line)
  local word, rest = line:match("^([^%s%d%p]+)(.*)$")
  if not word then
    return nil
  end
  local latin = word:gsub("لا", "b"):gsub("[\194-\244][\128-\191]*", keys)
  return latin ~= word and latin:match("^%a+$") and vim.fn.exists(":" .. latin) > 0 and latin .. rest or nil
end

function _G.arabic_command()
  return spelled(vim.fn.getcmdline())
end

local enter = vim.fn.maparg("<CR>", "c", false, true).callback
vim.keymap.set("c", "<CR>", function()
  if vim.fn.getcmdtype() == ":" and arabic_command() then
    return "<C-\\>ev:lua.arabic_command()<CR><CR>"
  end
  return enter and enter() or "<CR>"
end, { expr = true })
