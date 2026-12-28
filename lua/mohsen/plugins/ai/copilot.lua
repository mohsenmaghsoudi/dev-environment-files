-- for inline,
return {
  "zbirenbaum/copilot.lua",
  event = "InsertEnter",
  config = function()
    require("copilot").setup({
      suggestion = {
        enabled = true,
        auto_trigger = true,
        keymap = {
          accept = "<C-y>",
          next = "<C-'>",
          prev = "<C-;>",
          dismiss = "<C-e>",
        },
      },
      panel = { enabled = false },
    })
  end,
}
