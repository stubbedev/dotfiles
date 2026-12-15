-- Names and shebangs nvim leaves unset or types wrong, which shell-lsp serves.
vim.filetype.add({
  extension = {
    dash = "sh",
    Containerfile = "dockerfile",
  },
  filename = {
    [".bash_login"] = "sh",
    [".mkshrc"] = "sh",
  },
  pattern = {
    ["[^%.]+"] = function(_, bufnr)
      if bufnr < 0 then
        return nil
      end
      local first = vim.api.nvim_buf_get_lines(bufnr, 0, 1, false)[1] or ""
      if first:match("^#!%s*%S*/mksh%f[%s%z]") or first:match("^#!%s*%S*/env%s+mksh%f[%s%z]") then
        return "sh"
      end
    end,
  },
})
