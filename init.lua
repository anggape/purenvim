require('vim._core.ui2').enable({
  enable = true,
  msg = { target = 'msg' },
})

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '
vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true
vim.opt.number = true
-- vim.opt.relativenumber = true
vim.opt.mouse = 'a'
vim.opt.breakindent = true
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.signcolumn = 'yes'
vim.opt.updatetime = 250
vim.opt.timeoutlen = 300
vim.opt.winborder = 'single'
vim.opt.pumborder = 'single'
vim.opt.splitright = true
vim.opt.splitbelow = true
vim.opt.inccommand = 'split'
vim.opt.cursorline = true
vim.opt.scrolloff = 10
vim.opt.shortmess:append('c')
vim.opt.completeopt = {
  'menu',
  'menuone',
  'noinsert',
  'fuzzy',
  'popup',
}

vim.diagnostic.config({
  update_in_insert = true,
  virtual_text = true,
  signs = true,
})

local completion_trigger_chars = vim.split(
  ' '
    .. 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    .. 'abcdefghijklmnopqrstuvwxyz'
    .. '1234567890'
    .. '!$*+,-./:;=?^_`@<>{[',
  ''
)

local function smart_tab(key, direction)
  return key,
    function()
      if vim.fn.pumvisible() == 1 then
        return direction == 1 and '<C-n>' or '<C-p>'
      elseif vim.snippet.active({ direction = direction }) then
        return string.format('<Cmd>lua vim.snippet.jump(%d)<CR>', direction)
      else
        return key
      end
    end,
    { expr = true }
end

vim.keymap.set('i', smart_tab('<Tab>', 1))
vim.keymap.set('i', smart_tab('<S-Tab>', -1))
vim.keymap.set('i', '<CR>', function()
  return vim.fn.pumvisible() == 1 and '<C-y>' or '<CR>'
end, { expr = true })
vim.keymap.set('n', '<Esc>', function()
  vim.cmd.nohlsearch()
  _ = vim.snippet.active() and vim.snippet.stop()
end)

vim.api.nvim_create_autocmd('BufReadPost', {
  callback = function(args)
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')[1]
    local line_count = vim.api.nvim_buf_line_count(args.buf)
    if mark > 0 and mark <= line_count then
      vim.api.nvim_buf_call(args.buf, function()
        vim.cmd.normal({
          args = { 'g`"zz' },
          bang = true,
        })
      end)
    end
  end,
})

vim.api.nvim_create_autocmd('LspAttach', {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then
      return
    end

    -- neovim already set some default keymaps,
    -- see :help lsp-defaults
    vim.keymap.set('n', 'gd', vim.lsp.buf.definition)
    vim.keymap.set('n', '<leader>r', vim.lsp.buf.rename)
    vim.keymap.set('n', '<leader>h', vim.lsp.buf.hover)
    vim.keymap.set({ 'n', 'v' }, '<leader>f', vim.lsp.buf.format)

    local methods = vim.lsp.protocol.Methods
    if client:supports_method(methods.textDocument_completion) then
      local provider = client.server_capabilities.completionProvider
      if provider then
        provider.triggerCharacters = completion_trigger_chars
      end
      vim.lsp.completion.enable(true, client.id, args.buf, {
        autotrigger = true,
      })
    end

    if client:supports_method(methods.textDocument_signatureHelp) then
      vim.api.nvim_create_autocmd('InsertCharPre', {
        buffer = args.buf,
        callback = function()
          local char = vim.v.char
          if char ~= '(' and char ~= ',' then
            return
          end
          vim.schedule(function()
            vim.lsp.buf.signature_help({
              silent = true,
              focus = false,
            })
          end)
        end,
      })
    end

    local hlgroup =
      vim.api.nvim_create_augroup('purenvim-lsp-highlight', { clear = false })
    vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
      buffer = args.buf,
      group = hlgroup,
      callback = vim.lsp.buf.document_highlight,
    })

    vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
      buffer = args.buf,
      group = hlgroup,
      callback = vim.lsp.buf.clear_references,
    })

    vim.api.nvim_create_autocmd('LspDetach', {
      group = vim.api.nvim_create_augroup(
        'purenvim-lsp-detach',
        { clear = true }
      ),
      callback = function(args1)
        vim.lsp.buf.clear_references()
        vim.api.nvim_clear_autocmds({
          group = hlgroup,
          buffer = args1.buf,
        })
      end,
    })

    vim.api.nvim_create_autocmd('LspProgress', {
      buffer = args.buf,
      callback = function(args1)
        local value = args1.data.params.value
        vim.api.nvim_echo({ { value.message or 'done' } }, false, {
          id = 'lsp.' .. args1.data.params.token,
          kind = 'progress',
          source = 'vim.lsp',
          title = value.title,
          status = value.kind ~= 'end' and 'running' or 'success',
          percent = value.percentage,
        })
      end,
    })
  end,
})

-- enable all lsp, you can manually enable individual lsp if you want.
for _, config in pairs(vim.lsp.get_configs()) do
  vim.lsp.enable(config.name)
end

-- currently neovim 0.12 does not provide option to set
-- pum popup window border, so we do this hack.
local _complete_set = vim.api.nvim__complete_set
vim.api.nvim__complete_set = function(...) --- @diagnostic disable-line: duplicate-set-field
  local result = _complete_set(...)
  if not result.winid then -- winid return nil when its not visible.
    return result
  end

  if vim.api.nvim_win_is_valid(result.winid) then
    vim.api.nvim_win_set_config(result.winid, {
      border = vim.o.winborder,
    })
  end
  return result
end
