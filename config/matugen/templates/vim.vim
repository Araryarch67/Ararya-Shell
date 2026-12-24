" Written by matugen or by a theme from Ararya Shell Settings. Template: ~/.config/matugen/templates/vim.vim
hi clear
if exists("syntax_on") | syntax reset | endif
let g:colors_name = "ararya"

let s:bg     = "{{colors.surface_container_lowest.default.hex}}"
let s:low    = "{{colors.surface_container_low.default.hex}}"
let s:mid    = "{{colors.surface_container.default.hex}}"
let s:high   = "{{colors.surface_container_high.default.hex}}"
let s:top    = "{{colors.surface_container_highest.default.hex}}"
let s:line   = "{{colors.outline_variant.default.hex}}"
let s:dim    = "{{colors.outline.default.hex}}"
let s:text   = "{{colors.on_surface.default.hex}}"
let s:sub    = "{{colors.on_surface_variant.default.hex}}"
let s:accent = "{{colors.primary.default.hex}}"
let s:on     = "{{colors.on_primary.default.hex}}"
let s:second = "{{colors.secondary.default.hex}}"
let s:third  = "{{colors.tertiary.default.hex}}"
let s:red    = "#e5787a"
let s:green  = "#93c79a"
let s:yellow = "#e0bd84"
let s:orange = "#e3a37d"
let s:teal   = "#86c5bd"

function! s:h(names, fg, bg, attr = "NONE") abort
  for l:n in split(a:names)
    execute "hi" l:n "guifg=" .. (a:fg ==# "" ? "NONE" : a:fg) "guibg=" .. (a:bg ==# "" ? "NONE" : a:bg) "gui=" .. a:attr "cterm=" .. a:attr
  endfor
endfunction

call s:h("Normal", s:text, s:bg)
call s:h("LineNr LineNrAbove LineNrBelow FoldColumn SignColumn", s:line, s:bg)
call s:h("CursorLineNr", s:accent, s:bg, "bold")
call s:h("CursorLine CursorColumn ColorColumn", "", s:low)
call s:h("VertSplit EndOfBuffer NonText SpecialKey", s:high, s:bg)
call s:h("Visual VisualNOS", "", s:top)
call s:h("Search", s:on, s:yellow)
call s:h("IncSearch CurSearch", s:on, s:accent, "bold")
call s:h("MatchParen", s:accent, s:top, "bold")
call s:h("Pmenu", s:text, s:mid)
call s:h("PmenuSel WildMenu", s:on, s:accent, "bold")
call s:h("PmenuSbar", "", s:mid)
call s:h("PmenuThumb", "", s:line)
call s:h("Folded", s:dim, s:low)
call s:h("Directory Title", s:accent, "", "bold")
call s:h("ModeMsg MoreMsg Question", s:accent, "")
call s:h("ErrorMsg Error SpellBad", s:red, "")
call s:h("WarningMsg SpellCap", s:yellow, "")
call s:h("DiffAdd", s:green, s:low)
call s:h("DiffChange", s:yellow, s:low)
call s:h("DiffDelete", s:red, s:low)
call s:h("DiffText", s:on, s:yellow)
call s:h("StatusLine StatusLineNC StatusLineTerm StatusLineTermNC", s:dim, s:bg)
call s:h("TabLine TabLineFill", s:dim, s:bg)
call s:h("TabLineSel", s:text, s:high, "bold")

call s:h("Comment", s:dim, "", "italic")
call s:h("Keyword Statement Conditional Repeat Exception", s:third, "")
call s:h("Function", s:accent, "")
call s:h("String Character", s:green, "")
call s:h("Number Boolean Float Constant", s:orange, "")
call s:h("Type StorageClass Structure Typedef", s:yellow, "")
call s:h("Identifier", s:text, "")
call s:h("Operator Delimiter", s:sub, "")
call s:h("PreProc Include Define Macro", s:third, "")
call s:h("Special SpecialChar Tag", s:teal, "")
call s:h("Underlined", s:accent, "", "underline")
call s:h("Todo", s:on, s:yellow, "bold")

" status line pieces, see ~/.vim/vimrc
for [s:name, s:tone] in [["Normal", s:accent], ["Insert", s:green], ["Visual", s:third], ["Replace", s:red], ["Command", s:yellow]]
  call s:h("Ar" .. s:name, s:on, s:tone, "bold")
  call s:h("Ar" .. s:name .. "Cap", s:tone, s:bg)
endfor
call s:h("ArText", s:text, s:bg)
call s:h("ArDim", s:dim, s:bg)
call s:h("ArMod", s:yellow, s:bg)
