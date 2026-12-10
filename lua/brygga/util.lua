local M = {}

-- Neovim 0.13 moved the vim.uri_* functions into the vim.uri module and deprecated the old
-- names; 0.12 only has the old names. Resolve once here so call sites use one name.
local uri = vim.uri
M.uri_to_fname = uri and uri.to_fname or vim.uri_to_fname
M.uri_from_fname = uri and uri.from_fname or vim.uri_from_fname
M.uri_from_buf = uri and uri.from_buf or vim.uri_from_bufnr

--- True for buffers that hold a real file (not terminals, prompts or plugin UIs).
--- brygga's own diff buffers are excluded by name: a restored session (:restart on 0.13 saves one)
--- brings them back with buftype ''.
---@param buf integer
---@return boolean
function M.is_file_buffer(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then
    return false
  end
  local name = vim.api.nvim_buf_get_name(buf)
  return name ~= '' and not vim.startswith(name, 'brygga://')
end

--- Absolute path with symlinks resolved, as Neovim names buffers (/var/x is /private/var/x on macOS).
--- Relative paths are taken from the working directory. For a path that does not exist yet,
--- the nearest existing parent is resolved.
---@param path string
---@return string
function M.canonical(path)
  path = vim.fs.normalize(path)
  if not vim.startswith(path, '/') then
    path = vim.fs.joinpath(vim.fn.getcwd(), path)
  end
  local real = vim.uv.fs_realpath(path)
  if real then
    return real
  end
  local parent = vim.fs.dirname(path)
  if parent == path then
    return path
  end
  return vim.fs.joinpath(M.canonical(parent), vim.fs.basename(path))
end

--- Finds the loaded buffer for an absolute path. `bufnr()` is avoided because it pattern-matches.
---@param path string
---@return integer|nil
function M.find_buffer(path)
  path = M.canonical(path)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.fs.normalize(vim.api.nvim_buf_get_name(buf)) == path then
      return buf
    end
  end
end

--- Converts a 0-based byte column to the UTF-16 offset editors report.
---@param line string
---@param byte integer
---@return integer
function M.utf16_col(line, byte)
  byte = math.min(byte, #line)
  if byte <= 0 then
    return 0
  end
  local ok, col = pcall(vim.str_utfindex, line, 'utf-16', byte, false)
  return ok and col or byte
end

--- A window to show files in: the current one unless it is a terminal or other special buffer.
---@return integer
function M.editor_window()
  local current = vim.api.nvim_get_current_win()
  if vim.bo[vim.api.nvim_win_get_buf(current)].buftype == '' then
    return current
  end
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local config = vim.api.nvim_win_get_config(win)
    if config.relative == '' and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == '' then
      return win
    end
  end
  vim.cmd('aboveleft vnew')
  return vim.api.nvim_get_current_win()
end

return M
