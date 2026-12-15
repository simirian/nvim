-- simirian's Neovim
-- yicks color scheme inspired by
-- - github.com/sainnhe/gruvbox-material
-- - github.com/savq/melange-nvim,
-- - github.com/nanotech/jellybeans.vim
-- - github.com/xero/miasma.nvim

local red = { gui = "#d84038", tui = "Red" }       -- keywords, preprocessor
local orange = { gui = "#e27c38", tui = "Yellow" } -- functions, literals
local yellow = { gui = "#d1c64a", tui = "Yellow" } -- variables
local lime = { gui = "#8ead25", tui = "Green" }    -- types, modules
local green = { gui = "#4a9e25", tui = "Green" }   -- strings, links
local cyan = { gui = "#4bbfb4", tui = "Cyan" }     -- special strings
local blue = { gui = "#5984c1", tui = "Blue" }
local purple = { gui = "#8f5ccf", tui = "Magenta" }

local ttyblack = 0
local ttydark = 8
local ttylight = 7
local ttywhite = 15

local back = { gui = "#1e1d1c", tui = 0 }       -- normal background
local select = { gui = "#363432", tui = 0 }     -- selections, buffer markers, highlights
local border = { gui = "#4c4844", tui = 7 }     -- borders
local textdark = { gui = "#807870", tui = 8 }   -- dark text
local text = { gui = "#b0a8a0", tui = 7 }       -- normal text
local textlight = { gui = "#fffdfb", tui = 15 } -- standout text

vim.cmd("hi clear")
vim.g.colors_name = "yicks"

--- @class hlopts: vim.api.keyset.highlight
--- @field fg? {gui: string, tui: string | number}
--- @field bg? {gui: string, tui: string | number}
--- @field sp? {gui: string, tui: string | number}

--- Sets a highlight group. Thin wrapper for `vim.api.nvim_set_hl()` that can
--- take a single string argument to create a link.
--- @param group string The highlight group to set.
--- @param highlight string|hlopts The highlight options.
local function hi(group, highlight)
  local opts = vim.deepcopy(highlight --[[@as table]])
  if type(opts) == "string" then
    opts = { link = opts }
  else
    if highlight.fg then
      opts.fg = highlight.fg.gui
      opts.ctermfg = opts.ctermfg or highlight.fg.tui
    end
    if highlight.bg then
      opts.bg = highlight.bg.gui
      opts.ctermbg = opts.ctermbg or highlight.bg.tui
    end
    if highlight.sp then
      opts.sp = highlight.sp.gui
    end
  end
  vim.api.nvim_set_hl(0, group, opts)
end

-- :h highlight-groups highlights

-- normal and virtual text
hi("Normal", { fg = text, bg = back })
hi("NormalNC", "Normal")

hi("NonText", { fg = textdark })
hi("Folded", { fg = textdark })
hi("SpecialKey", { fg = textdark })
hi("Whitespace", "NonText")

hi("MatchParen", { fg = textlight })
hi("Conceal", { fg = textlight })

hi("EndOfBuffer", { fg = textdark })

-- selection
hi("Visual", { bg = select, ctermfg = ttyblack, ctermbg = ttylight })
hi("VisualNOS", "Visual")
hi("QuickFixLine", "Visual")

-- search
hi("Search", { fg = back, bg = yellow })
hi("CurSearch", "Search")
hi("IncSearch", "Search")
hi("Substitute", "Search")

-- spelling
hi("SpellBad", { sp = red, undercurl = true })
hi("SpellCap", { sp = yellow, undercurl = true })
hi("SpellLocal", { sp = lime, underdashed = true })
hi("SpellRare", { sp = lime, underdashed = true })

-- cursor
hi("Cursor", { fg = back, bg = textlight })
hi("lCursor", "Cursor")
hi("CursorIM", "Cursor")
hi("TermCursor", "Cursor")

-- buffer markers
hi("CursorLine", { bg = select })
hi("CursorColumn", "CursorLine")
hi("ColorColumn", { bg = select, ctermbg = "Yellow" })

-- status column
hi("LineNr", { fg = textdark })
hi("LineNrAbove", "LineNr")
hi("LineNrBelow", "LineNr")
hi("FoldColumn", "LineNr")
hi("SignColumn", { fg = textdark })

hi("CursorLineNr", { fg = yellow })
hi("CursorLineFold", "CursorLineNr")
hi("CursorLineSign", "CursorLineNr")

-- borders
hi("WinSeparator", { fg = textdark })
hi("MsgSeparator", "WinSeparator")

hi("StatusLine", { fg = yellow, bg = border, ctermfg = "Yellow", ctermbg = ttydark })
hi("StatusLineNC", { fg = text, bg = border, ctermbg = ttydark })
hi("StatusLineTerm", "StatusLine")
hi("StatusLineTermNC", "StatusLineNC")

hi("TabLine", { fg = text, bg = select, ctermbg = ttyblack })
hi("TabLineFill", { fg = text, bg = border, ctermbg = ttyblack })
hi("TabLineSel", { fg = back, bg = yellow, ctermfg = "Yellow", ctermbg = ttyblack })

hi("WinBar", "StatusLine")
hi("WinBarNC", "StatusLineNC")

hi("User1", { fg = back, bg = yellow, ctermfg = "Yellow", ctermbg = ttyblack })
hi("User2", { fg = yellow, bg = select, ctermfg = "Yellow", ctermbg = ttyblack })

-- floats
hi("NormalFloat", { fg = text, bg = back })
hi("FloatBorder", { fg = textdark, bg = back })
hi("FloatShadow", { fg = textdark, bg = back })
hi("FloatShadowThrough", "FloatShadow")
hi("FloatTitle", "NormalFloat")
hi("FloatFooter", "FloatTitle")

-- popup menu
hi("Pmenu", "NormalFloat")
hi("PmenuKind", "Pmenu")
hi("PmenuExtra", "Pmenu")
hi("PmenuMatch", { fg = textdark, ctermfg = "Yellow" })

hi("PmenuSel", { fg = yellow, bg = select })
hi("PmenuKindSel", "PmenuSel")
hi("PmenuExtraSel", "PmenuSel")
hi("PmenuMatchSel", { fg = orange, ctermfg = "Red" })

hi("PmenuSbar", { bg = border })
hi("PmenuThumb", { bg = yellow })
hi("PmenuBorder", "FloatBorder")
hi("PmenuShadow", "FloatShadow")
hi("PmenuShadowThrough", "PmenuShadow")
hi("WildMenu", "Pmenu")

-- messages
hi("MsgArea", "Normal")
hi("ModeMsg", { fg = yellow })
hi("MoreMsg", { fg = blue })
hi("Question", "MoreMsg")
hi("Title", "MoreMsg")

hi("OkMsg", "Ok")
hi("WarningMsg", "Warning")
hi("ErrorMsg", "Error")
hi("StderrMsg", "ErrorMsg")
hi("StdoutMsg", "Normal")

-- misc
hi("Directory", { fg = yellow })
hi("SnippetTabstop", "Visual")
hi("SnippetTabstopActive", "SnippetTabstop")
-- no idea what these are
hi("ComplMatchIns", { fg = purple, bg = red })
hi("PreInsert", { fg = purple, bg = red })
hi("ComplHint", { fg = purple, bg = red })
hi("ComplHintMore", { fg = purple, bg = red })

-- syntax highlights (:h group-name, :h treesitter-highlight-groups)
-- Worth noting that :h lsp-semantic-highlight exists, but those groups are
-- automatically linked to the treesitter groups, so manually defining them
-- isn't needed.

-- variables
hi("Identifier", { fg = yellow, ctermfg = ttylight })
hi("@variable", "Identifier")
hi("@variable.builtin", "@variable")
hi("@variable.parameter", "@variable")
hi("@variable.parameter.builtin", "@variable.builtin")
hi("@variable.member", "@property")

-- constants
hi("Constant", { fg = yellow, ctermfg = ttylight })
hi("@constant", "Constant")
hi("@constant.builtin", "@constant")
hi("@constant.macro", "@constant")

-- includes
hi("Include", { fg = lime })
hi("@module", "Include")
hi("@module.builtin", "@module")
-- goto labels
hi("Label", "Statement")
hi("@label", "Label")

-- strings
hi("String", { fg = green, ctermfg = "DarkGreen" })
hi("@string", "String")
hi("@string.documentation", "@string")
hi("@string.special", { fg = cyan, ctermfg = "Green" })
hi("@string.regexp", "@string.special")
hi("@string.escape", "@string.regexp")
hi("@string.special.symbol", "@string.regexp")
hi("@string.special.path", "@string.regexp")
hi("@string.special.url", "@string.regexp")

-- characters
hi("Character", { fg = cyan })
hi("@character", "Character")
hi("@character.special", "@character")

-- boolean literal
hi("Boolean", { fg = orange, ctermfg = ttylight })
hi("@boolean", "Boolean")
-- numbers
hi("Number", { fg = orange, ctermfg = ttylight })
hi("@number", "Number")
hi("Float", "Number")
hi("@number.float", "Float")

-- types
hi("Type", { fg = lime, ctermfg = ttywhite })
hi("StorageClass", "Type")
hi("Structure", "Type")
hi("Typedef", "Type")
hi("@type", "Type")
hi("@type.builtin", "@type")
hi("@type.definition", "@type")

hi("@attribute", { fg = blue })
hi("@attribute.builtin", "@attribute")
hi("@property", { fg = text })

-- functions
hi("Function", { fg = orange })
hi("@function", "Function")
hi("@function.builtin", "@function")
hi("@function.call", "@function")
hi("@function.macro", "@function")
hi("@function.method", "@function")
hi("@function.method.call", "@function")

-- most symbols
hi("Operator", { fg = text, ctermfg = ttylight })
hi("@constructor", "@operator")
hi("@operator", "Operator")

-- keywords
hi("Statement", { fg = red })
hi("Keyword", "Statement")
hi("@keyword", "Keyword")
hi("@keyword.coroutine", "@keyword")
hi("@keyword.function", "@keyword")
hi("@keyword.operator", "@keyword")
hi("@keyword.import", "@keyword")
hi("@keyword.type", "@keyword")
hi("@keyword.modifier", "@keyword")
hi("Repeat", "Statement")
hi("@keyword.repeat", "Repeat")
hi("@keyword.return", "@keyword")
hi("Debug", { fg = cyan })
hi("@keyword.debug", "Debug")
hi("Exception", "Statement")
hi("@keyword.exception", "Exception")

-- conditionals
hi("Conditional", "Statement")
hi("@keyword.conditional", "Conditional")
hi("@keyword.conditional.ternary", { fg = text }) -- makes {} white

-- preprocessor
hi("PreProc", { fg = red })
hi("Macro", "PreProc")
hi("PreCondit", "PreProc")
hi("@keyword.directive", "PreProc")
hi("Define", "PreProc")
hi("@keyword.directivedefine", "Define")

-- punctuation
hi("Special", { fg = text })
hi("SpecialChar", "Special")
hi("Delimiter", "Special")
hi("@punctuation.delimiter", "Delimiter")
hi("@punctuation.bracket", "@punctuation.delimiter")
hi("@punctuation.special", "@punctuation.delimiter")

-- comments
hi("Comment", { fg = textdark })
hi("@comment", "Comment")
hi("SpecialComment", "Comment")
hi("@comment.documentation", "SpecialComment")

hi("@comment.error", { fg = red })
hi("@comment.warning", { fg = orange })
hi("@comment.todo", { fg = back, bg = yellow, ctermfg = "Blue", ctermbg = ttyblack })
hi("@comment.note", { fg = back, bg = cyan, ctermfg = "Cyan", ctermbg = ttyblack })

-- markup
hi("@markup.heading", { fg = yellow })
hi("@markup.heading.1.delimiter.vimdoc", {})
hi("@markup.heading.2.delimiter.vimdoc", {})

hi("@markup.quote", { fg = text })
hi("@markup.math", { fg = blue })

hi("@markup.link", { fg = green })
hi("@markup.link.label", "@markup.link")
hi("@markup.link.url", { fg = green, sp = green, underline = true, ctermfg = "DarkGreen", cterm = {} })

hi("@markup.raw", { fg = textdark })
hi("@markup.raw.block", "@markup.raw")

hi("@markup.list", { fg = text })
hi("@markup.list.checked", "@markup.list")
hi("@markup.list.unchecked", "@markup.list")

-- diffs
hi("DiffAdd", { fg = green })
hi("DiffChange", { fg = blue })
hi("DiffDelete", { fg = red })
hi("DiffText", { fg = yellow })
hi("DiffTextAdd", "DiffText")
hi("Added", "DiffAdd")
hi("Changed", "DiffChange")
hi("Removed", "DiffDelete")
hi("@diff.plus", "DiffAdd")
hi("@diff.minus", "DiffDelete")
hi("@diff.delta", "DiffChange")

-- tags
hi("Tag", { fg = green })
hi("@tag", "Tag")
hi("@tag.builtin", { fg = cyan })
hi("@tag.attribute", { fg = text })
hi("@tag.delimiter", { fg = text })

-- no idea what these do
hi("Underlined", { underline = true })
hi("Ignore", { italic = true, fg = textdark })
hi("Todo", { fg = back, bg = yellow })

-- diagnostics (:h diagnostic-highlights)
hi("Error", { fg = red })
hi("Warning", { fg = orange })
hi("Info", { fg = blue })
hi("Hint", { fg = cyan })
hi("Ok", { fg = green })
hi("DiagnosticError", "Error")
hi("DiagnosticWarn", "Warning")
hi("DiagnosticInfo", "Info")
hi("DiagnosticHint", "Hint")
hi("DiagnosticOk", "Ok")
hi("DiagnosticUnderlineError", { sp = red, undercurl = true })
hi("DiagnosticUnderlineWarn", { sp = orange, undercurl = true })
hi("DiagnosticUnderlineInfo", { sp = blue, undercurl = true })
hi("DiagnosticUnderlineHint", { sp = cyan, undercurl = true })
hi("DiagnosticUnderlineOk", { sp = green, undercurl = true })
hi("DiagnosticDeprecated", { fg = textdark })

-- lsp kinds for kind icons
hi("MethodKind", { fg = orange })
hi("UnitKind", { fg = blue })
hi("ModuleKind", { fg = lime })
hi("EventKind", { fg = cyan })
hi("FolderKind", { fg = yellow })
hi("TextKind", { fg = green })
hi("FileKind", { fg = text })
hi("ColorKind", { fg = blue })
hi("OperatorKind", { fg = text })
hi("EnumMemberKind", { fg = green })
hi("TypeParameterKind", { fg = lime })
hi("EnumKind", { fg = lime })
hi("InterfaceKind", { fg = lime })
hi("ConstantKind", { fg = yellow })
hi("ConstructorKind", { fg = orange })
hi("FunctionKind", { fg = orange })
hi("ClassKind", { fg = lime })
hi("KeywordKind", { fg = red })
hi("ValueKind", { fg = orange })
hi("VariableKind", { fg = yellow })
hi("PropertyKind", { fg = text })
hi("FieldKind", { fg = text })
hi("StructKind", { fg = lime })
hi("ReferenceKind", { fg = blue })
hi("SnippetKind", { fg = blue })

-- calendir groups
hi("CalDay", { fg = text, bg = select })
hi("CalToday", { fg = back, bg = yellow })
hi("CalNoToday", { fg = back, bg = text })
hi("CalOther", { fg = textdark, bg = select })
hi("CalNoOther", { fg = textdark })

-- icon highlights
hi("IconRed", { fg = red })
hi("IconOrange", { fg = orange })
hi("IconYellow", { fg = yellow })
hi("IconLime", { fg = lime })
hi("IconGreen", { fg = green })
hi("IconCyan", { fg = cyan })
hi("IconBlue", { fg = blue })
hi("IconPurple", { fg = purple })
hi("IconWhite", { fg = textlight })
hi("IconGray", { fg = textdark })
