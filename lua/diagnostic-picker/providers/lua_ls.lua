-- lua-language-server provider
-- Pushes Lua.diagnostics.disable (array of suppressed check names) and
-- Lua.diagnostics.severity (selected level) via didChangeConfiguration.

local Provider = require("diagnostic-picker.provider_base")

local LuaLsProvider = setmetatable({}, { __index = Provider })
LuaLsProvider.__index = LuaLsProvider

function LuaLsProvider.new(config)
  return setmetatable(Provider.new(config), LuaLsProvider)
end

function LuaLsProvider:apply_config(current_state, bufnr)
  local buf_state = (bufnr and current_state[bufnr]) or {}
  local disable = {}
  for _, section in ipairs(self.sections) do
    if section.kind == "category" then
      local val = buf_state[section.id]
      if val == nil then val = section.default ~= false end
      if not val then
        table.insert(disable, section.id)
      end
    end
  end
  table.sort(disable)
  return self:apply_lsp_settings({ Lua = { diagnostics = { disable = disable } } }, bufnr)
end

-- lazydev.nvim answers lua_ls from its own cached copy of client.settings, so
-- have it rebuild that copy; it then notifies the server itself.
function LuaLsProvider:apply_lsp_settings(settings, bufnr)
  local result = Provider.apply_lsp_settings(self, settings, bufnr)
  local lazydev = package.loaded["lazydev.buf"]
  if lazydev and lazydev.update then pcall(lazydev.update) end

  -- lua_ls reads the new settings but only re-checks a file on its next edit or
  -- save. Tell it the open files were saved, so the change shows at once.
  for _, client in ipairs(vim.lsp.get_clients({ name = self.lsp_name, bufnr = bufnr })) do
    for buf in pairs(client.attached_buffers or {}) do
      client:notify("textDocument/didSave", {
        textDocument = vim.lsp.util.make_text_document_params(buf),
      })
    end
  end
  return result
end

function LuaLsProvider:is_installed()
  return vim.fn.executable("lua-language-server") == 1
end

return LuaLsProvider
