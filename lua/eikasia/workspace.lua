---Project directory used to pick a session and start the TUI.
---
---The workspace is the git root of the file in the current buffer. When that
---file is not inside a git repository, it is the file's own directory. Buffers
---without a file (scratch, terminal, …) fall back to Neovim's working directory.
local M = {}

---@param dir string
---@return string?
local function git_root(dir)
  -- `vim.fs.root` walks the parents itself, so the common case costs a few
  -- `stat` calls instead of a synchronous `git` subprocess per prompt. A
  -- worktree or submodule has a `.git` *file*, which matches as well.
  local root = vim.fs.root(dir, ".git")
  if root then
    return vim.fs.normalize(root)
  end
  -- `git` also resolves repositories through GIT_DIR/GIT_WORK_TREE, which
  -- leave no `.git` entry in any parent directory.
  local has_env_repo = (vim.env.GIT_DIR or "") ~= "" or (vim.env.GIT_WORK_TREE or "") ~= ""
  if not has_env_repo or vim.fn.executable("git") ~= 1 then
    return nil
  end
  local out = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--show-toplevel" })
  if vim.v.shell_error ~= 0 then
    return nil
  end
  local found = out and out[1]
  if not found or found == "" then
    return nil
  end
  return vim.fs.normalize(found)
end

---Workspace of a buffer.
---@param buf? integer
---@return string
function M.cwd(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= "" then
    return vim.fn.getcwd()
  end

  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then
    return vim.fn.getcwd()
  end

  local file = vim.fs.normalize(vim.fn.fnamemodify(name, ":p"))
  local dir = vim.fn.fnamemodify(file, ":h")
  return git_root(dir) or dir
end

return M
