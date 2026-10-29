-- rust-tools
local rust_opts = {
    tools = {
        -- see https://github.com/mrcjkb/rustaceanvim/blob/master/lua/rustaceanvim/config/internal.lua#L34C6-L34C6
        -- for available options
        float_win_config = {
            border = "rounded"
        },
        enable_clippy = true,
    },
    -- all the opts to send to nvim-lspconfig
    -- these override the defaults set by rust-tools.nvim
    -- see https://github.com/neovim/nvim-lspconfig/blob/master/CONFIG.md#rust_analyzer
    server = {
        ---@param project_root string Path to the project root
        settings = {
            -- to enable rust-analyzer settings visit:
            -- https://github.com/rust-analyzer/rust-analyzer/blob/master/docs/user/generated_config.adoc
            ["rust-analyzer"] = {
                checkOnSave = true,
                check = { command = "clippy", extraArgs = { '--no-deps' } },
                cargo = {
                    -- features = { "master" },
                    -- noDefaultFeatures = false
                    unsetTest = {
                        -- "system_master",
                        -- "ethercat_master",
                        -- "common"
                    }
                },
                procMacro = {
                    enable = true,
                },
                inlayHints = {
                    maxLength = 10,
                    parameterHints = {
                        enable = true,
                    },
                },
                rustfmt = { extraArgs = { '+nightly' } },
            }
        },
        on_attach = function(client, buff_nr)
            if client.server_capabilities.documentSymbolProvider then
                require('nvim-navic').attach(client, buff_nr)
            end
            if client.server_capabilities.inlayHintProvider then
                vim.lsp.inlay_hint.enable(true, { buffnr = buff_nr })
                vim.api.nvim_set_hl(0, 'LspInlayHint', { link = 'Comment' })
            end
        end,
    },
}
vim.g.rustaceanvim = rust_opts

-- rustaceanvim only attaches from its ftplugin, which runs once per FileType.
-- If rust-analyzer dies or detaches (crash, workspace reload, a buffer closed
-- out from under it), the buffer stays orphaned until a manual `:e`: completion
-- goes quiet and semantic-token highlighting disappears.
-- Re-attach lazily whenever we land in an unattached rust buffer.
local function reattach_rust_analyzer(bufnr)
    if not vim.api.nvim_buf_is_valid(bufnr) then return end
    if vim.bo[bufnr].filetype ~= 'rust' or vim.bo[bufnr].buftype ~= '' then return end
    if #vim.lsp.get_clients({ bufnr = bufnr, name = 'rust-analyzer' }) > 0 then return end
    pcall(function() require('rustaceanvim.lsp').start(bufnr) end)
end

local rust_reattach = vim.api.nvim_create_augroup('rust_analyzer_reattach', { clear = true })

vim.api.nvim_create_autocmd({ 'BufEnter', 'FocusGained' }, {
    group = rust_reattach,
    pattern = '*.rs',
    callback = function(ev) reattach_rust_analyzer(ev.buf) end,
})

vim.api.nvim_create_autocmd('LspDetach', {
    group = rust_reattach,
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)
        if not client or client.name ~= 'rust-analyzer' then return end
        vim.defer_fn(function() reattach_rust_analyzer(ev.buf) end, 500)
    end,
})
