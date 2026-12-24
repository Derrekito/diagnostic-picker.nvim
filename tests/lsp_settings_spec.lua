-- Tests for the paths a settings-only provider (pylsp, bash-ls, lua-ls) depends on:
-- toggling an option in the picker, and pushing settings to a running client.

local Provider = require("diagnostic-picker.provider_base")
local state = require("diagnostic-picker.state")

local function make_provider()
  return Provider.new({
    provider = "test",
    lsp_name = "test_ls",
    filetypes = { "test" },
    sections = {
      {
        id = "checks", title = "Checks", kind = "toggle",
        items = { { name = "on", default = true }, { name = "off", default = false } },
      },
      {
        id = "level", title = "Level", kind = "radio",
        items = { { name = "low", default = true }, { name = "high" } },
      },
    },
  })
end

local function option(provider, name, bufnr)
  for _, opt in ipairs(provider:get_language_options(bufnr)) do
    if opt.name == name then return opt end
  end
end

describe("Provider:set_language_option", function()
  local key = 4242
  before_each(function() state.state[key] = nil end)
  after_each(function() state.state[key] = nil end)

  it("flips a toggle from its default, and back", function()
    local p = make_provider()
    for _, name in ipairs({ "on", "off" }) do
      local initial = option(p, name, key).is_selected
      p:set_language_option(option(p, name, key), name, key)
      assert.equals(not initial, option(p, name, key).is_selected)
      p:set_language_option(option(p, name, key), name, key)
      assert.equals(initial, option(p, name, key).is_selected)
    end
  end)

  it("selects a radio item", function()
    local p = make_provider()
    p:set_language_option(option(p, "high", key), "high", key)
    assert.is_true(option(p, "high", key).is_selected)
    assert.is_false(option(p, "low", key).is_selected)
  end)

  it("is available to the bundled pylsp and bash-ls providers", function()
    local reg = require("diagnostic-picker.provider")
    reg.load_providers()
    for ft, name in pairs({ python = "pyflakes", sh = "SC2086" }) do
      local p = reg.get_for_filetype(ft)
      state.state[key] = nil
      p:set_language_option(option(p, name, key), name, key)
      assert.is_false(option(p, name, key).is_selected)
    end
  end)
end)

describe("Provider LSP client calls", function()
  local get_clients, defer_fn
  before_each(function() get_clients, defer_fn = vim.lsp.get_clients, vim.defer_fn end)
  after_each(function() vim.lsp.get_clients, vim.defer_fn = get_clients, defer_fn end)

  it("updates client.settings, which servers read back, and notifies", function()
    local sent
    local client = { settings = { a = { keep = 1, list = { "x", "y" } } }, config = {} }
    client.notify = function(self, method, params)
      assert.equals(client, self)
      sent = { method = method, params = params }
    end
    vim.lsp.get_clients = function() return { client } end

    make_provider():apply_lsp_settings({ a = { list = { "z" } } }, 1)

    assert.same({ a = { keep = 1, list = { "z" } } }, client.settings)
    assert.equals("workspace/didChangeConfiguration", sent.method)
    assert.same(client.settings, sent.params.settings)
  end)

  it("stops clients through the client method", function()
    local stopped
    local client = { id = 1 }
    client.stop = function(self) stopped = self end
    vim.lsp.get_clients = function() return { client } end
    vim.defer_fn = function() end

    make_provider():restart_lsp(1)

    assert.equals(client, stopped)
  end)
end)
