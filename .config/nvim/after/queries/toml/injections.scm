; extends

; Adapted from the mise Neovim Cookbook. Only mise config files are
; eligible. Handle plain run strings, multiline shell and Python shebangs.
((pair
  (bare_key) @_key
  (string) @injection.content)
  (#eq? @_key "run")
  (#dotfiles-mise?)
  (#not-lua-match? @injection.content "^['\"]['\"]['\"]")
  (#offset! @injection.content 0 1 0 -1)
  (#set! injection.include-children)
  (#set! injection.language "bash"))

((pair
  (bare_key) @_key
  (string) @injection.content)
  (#eq? @_key "run")
  (#dotfiles-mise?)
  (#lua-match? @injection.content "^['\"]['\"]['\"]")
  (#not-lua-match? @injection.content "^['\"]['\"]['\"]%s*#!")
  (#offset! @injection.content 0 3 0 -3)
  (#set! injection.include-children)
  (#set! injection.language "bash"))

((pair
  (bare_key) @_key
  (string) @injection.content)
  (#eq? @_key "run")
  (#dotfiles-mise?)
  (#lua-match? @injection.content "^['\"]['\"]['\"]%s*#![^\n]*python")
  (#offset! @injection.content 0 3 0 -3)
  (#set! injection.include-children)
  (#set! injection.language "python"))

((pair
  (bare_key) @_key
  (string) @injection.content)
  (#eq? @_key "run")
  (#dotfiles-mise?)
  (#lua-match? @injection.content "^['\"]['\"]['\"]%s*#![^\n]*bash")
  (#offset! @injection.content 0 3 0 -3)
  (#set! injection.include-children)
  (#set! injection.language "bash"))
