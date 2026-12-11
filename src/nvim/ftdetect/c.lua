-- Extensions nvim leaves unset or types as something else, but which clangd
-- should serve in a C/C++ project. `.t` is read as `tads` and `.tpp` as
-- `tpp` by the builtin table.
vim.filetype.add({
  extension = {
    CP = "cpp",
    cp = "cpp",
    ["h++"] = "cpp",
    t = "cpp",
    tpp = "cpp",
  },
})
