" Keep Dadbod's per-adapter capabilities (including filter vs input) intact.
" Only the exact password-free profile IDs registered at startup use a helper.
if exists('s:loaded')
  finish
endif
let s:loaded = 1

function! s:tables(scheme, cmd) abort
  " Native table helpers spawn clients directly. Use the same query through
  " the wrapper so table discovery uses the selected account too.
  if a:scheme ==# 'postgresql'
    let rows = db#systemlist(a:cmd + ['--no-psqlrc', '-tA', '-c', '\dtvm'])
    return map(filter(rows, 'v:val =~# "|"'), 'split(v:val, "|")[1]')
  elseif a:scheme ==# 'mysql' || a:scheme ==# 'mariadb'
    return db#systemlist(a:cmd + ['-e', 'show tables'])[1:]
  elseif a:scheme ==# 'sqlserver'
    let sql = 'SET NOCOUNT ON; SELECT TABLE_NAME FROM information_schema.tables ORDER BY TABLE_NAME'
    return db#systemlist(a:cmd + ['-h-1', '-W', '-Q', sql])
  elseif a:scheme ==# 'clickhouse'
    return db#systemlist(a:cmd + ['--query', 'SHOW TABLES FORMAT TSV'])
  endif
  return []
endfunction

function! s:dispatch(native, method, args) abort
  let fn = a:native . a:method
  let url = get(a:args, 0, '')
  if type(url) != v:t_string || url !~# '^[a-z0-9_]\+://.*#nvim-' || a:method ==# 'massage'
    return call(fn, a:args)
  endif
  if !has_key(g:mohsen_db_commands, url)
    throw 'DB: Unknown database profile. Check :DBProfiles.'
  endif
  let profile = g:mohsen_db_commands[url]
  if a:method ==# 'canonicalize'
    return url
  elseif a:method ==# 'tables'
    return s:tables(split(url, ':')[0], profile.prefix + call(a:native . 'interactive', [profile.url]))
  elseif a:method =~# '^complete_'
    " A profile is bound to a single destination.
    return []
  endif
  let result = call(fn, [profile.url] + a:args[1:])
  if index(['input', 'interactive', 'filter'], a:method) >= 0
    return profile.prefix + result
  endif
  return result
endfunction

" Dadbod checks exists('*prefix_method') before choosing a code path.
" Forward only methods actually implemented by each installed adapter.
for [s:scheme, s:adapter] in items(g:mohsen_db_schemes)
  let s:native = 'db#adapter#' . s:adapter . '#'
  execute 'runtime autoload/db/adapter/' . s:adapter . '.vim'
  for s:method in ['canonicalize', 'interactive', 'filter', 'input', 'auth_input', 'auth_pattern',
        \ 'tables', 'complete_database', 'complete_opaque', 'complete_fragment', 'dbext',
        \ 'input_extension', 'output_extension', 'massage', 'test_file', 'test_directory']
    if exists('*' . s:native . s:method)
      execute 'function! mohsen#db#' . s:scheme . '_' . s:method . "(...) abort\n"
            \ . '  return s:dispatch(' . string(s:native) . ', ' . string(s:method) . ", a:000)\n"
            \ . 'endfunction'
    endif
  endfor
endfor
