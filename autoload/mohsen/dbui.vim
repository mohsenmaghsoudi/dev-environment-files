" Work on the live drawer. Passing it through Lua would copy its dictionaries.
function! mohsen#dbui#refresh(name, url) abort
  let drawer = db_ui#drawer#get()
  if empty(drawer)
    return
  endif
  " DBUI compares URLs case-insensitively. A database or file name can
  " differ only in case. Evict just that project entry, leaving b:db intact.
  let dbs = drawer.dbui.dbs
  let key = a:name . '_g:dbs'
  if !empty(a:name) && has_key(dbs, key) && dbs[key].url !=# db_ui#resolve(a:url)
    call remove(dbs, key)
  endif
  call drawer.dbui.populate_dbs()
  call drawer.render()
endfunction
