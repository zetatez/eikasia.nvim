---eikasia.nvim commands, <Plug> mappings and statusline highlights.
---
---The API is loaded on first use: only commands and mappings need to exist at
---startup, so an editor start does not pull in the RPC client, launcher and
---context stack for a plugin that may never be used in that session.
---@return table
local function eikasia()
  return require("eikasia")
end

---Statusline component used as `%{%v:lua.eikasia_statusline()%}`. Defined at
---startup because the statusline refers to it by name, not through `require`.
_G.eikasia_statusline = function()
  return eikasia().statusline()
end

---@param name string
---@param fn fun(args: table)
---@param opts? table
local function cmd(name, fn, opts)
  vim.api.nvim_create_user_command(name, fn, vim.tbl_extend("force", { force = true }, opts or {}))
end

---@param from_line integer
---@param from_col integer
---@param to_line integer
---@param to_col integer
---@param kind string
---@return eikasia.Context.Range
local function make_range(from_line, from_col, to_line, to_col, kind)
  from_col, to_col = math.max(0, from_col), math.max(0, to_col)
  if from_line > to_line or (from_line == to_line and from_col > to_col) then
    from_line, to_line = to_line, from_line
    from_col, to_col = to_col, from_col
  end
  if kind == "block" and from_col > to_col then
    from_col, to_col = to_col, from_col
  end
  if kind == "line" then
    from_col, to_col = 0, math.huge
  end
  return { from = { from_line, from_col }, to = { to_line, to_col }, kind = kind }
end

---@return eikasia.Context.Range?
local function visual_range()
  local from = vim.fn.getpos("'<")
  local to = vim.fn.getpos("'>")
  if from[2] == 0 or to[2] == 0 then
    return nil
  end
  local mode = vim.fn.visualmode()
  local kind = (mode == "V" and "line") or (mode == "\22" and "block") or "char"
  return make_range(from[2], from[3] - 1, to[2], to[3] - 1, kind)
end

---@return eikasia.Context.Range?
local function current_visual_range()
  local mode = vim.fn.mode()
  if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    return visual_range()
  end
  local from = vim.fn.getpos("v")
  local to = vim.fn.getpos(".")
  if from[2] == 0 or to[2] == 0 then
    return nil
  end
  local kind = (mode == "V" and "line") or (mode == "\22" and "block") or "char"
  return make_range(from[2], from[3] - 1, to[2], to[3] - 1, kind)
end

---@param args table
---@return eikasia.Context.Range?
local function command_range(args)
  if args.range <= 0 then
    return nil
  end
  if args.range == 2 then
    local range = visual_range()
    if range and range.from[1] == args.line1 and range.to[1] == args.line2 then
      return range
    end
  end
  return {
    from = { args.line1, 0 },
    to = { args.line2, math.huge },
    kind = "line",
  }
end

cmd("Eikasia", function(args)
  eikasia().toggle({ session = args.args ~= "" and args.args or nil })
end, { nargs = "?", desc = "eikasia: toggle the TUI terminal" })

cmd("EikasiaAsk", function(args)
  local range = command_range(args)
  local text = args.args
  if range and text ~= "" and not text:find("@", 1, true) then
    text = "@this: " .. text
  end
  if text == "" then
    text = "@this: "
  end
  eikasia().ask(text, range)
end, { nargs = "*", range = true, desc = "eikasia: ask in a floating prompt" })

cmd("EikasiaSelect", function()
  eikasia().select()
end, { desc = "eikasia: choose a prompt" })

--============================================================================
-- <Plug> mappings
--============================================================================

vim.keymap.set("n", "<Plug>(EikasiaAsk)", function()
  eikasia().ask("@this: ")
end, { silent = true, desc = "eikasia: ask about this" })

vim.keymap.set("x", "<Plug>(EikasiaAsk)", function()
  local range = current_visual_range()
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "x", false)
  eikasia().ask("@this: ", range)
end, { silent = true, desc = "eikasia: ask about the selection" })

vim.keymap.set("n", "<Plug>(EikasiaSelect)", function()
  eikasia().select()
end, { silent = true, desc = "eikasia: select" })

vim.keymap.set("x", "<Plug>(EikasiaSelect)", function()
  eikasia().select()
end, { silent = true, desc = "eikasia: select" })

vim.keymap.set("n", "<Plug>(EikasiaOperator)", function()
  return eikasia().operator("@this")
end, { expr = true, silent = true, desc = "eikasia: send range" })

vim.keymap.set("n", "<Plug>(EikasiaToggle)", function()
  eikasia().toggle()
end, { silent = true, desc = "eikasia: toggle the TUI" })

--============================================================================
-- Highlights
--============================================================================

local HIGHLIGHTS = {
  EikasiaStatusIdle = "Comment",
  EikasiaStatusRunning = "DiagnosticOk",
  EikasiaStatusAttention = "DiagnosticWarn",
  EikasiaStatusError = "DiagnosticError",
  EikasiaStatusPaused = "DiagnosticInfo",
  EikasiaStatusName = "Title",
  EikasiaStatusMeta = "Comment",
}

local function apply_highlights()
  for group, link in pairs(HIGHLIGHTS) do
    vim.api.nvim_set_hl(0, group, { link = link, default = true })
  end
end

apply_highlights()
local group = vim.api.nvim_create_augroup("eikasia-highlights", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", {
  group = group,
  callback = apply_highlights,
})
