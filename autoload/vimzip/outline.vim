vim9script
# The outline's (F3, tagbar's) languages: tagbar had none for JSX, TSX, Elixir, Terraform, YAML ..., and
# in a file it knows nothing of the one of the file before stayed, whose lines Enter then opened

# (kind: ctags' letter:the group's name)
const Own: dict<list<any>> = {
  elixir: ['elixir', {m: 'modules:module', p: 'protocols:protocol', i: 'implementations:implementation', a: 'macros', d: 'delegates', f: 'functions',
    c: 'callbacks', e: 'exceptions', g: 'guards', t: 'tests', y: 'types'}],
  terraform: ['terraform', {r: 'resources', d: 'data', m: 'modules', v: 'variables', o: 'outputs', l: 'locals', p: 'providers'}],
  ps1: ['powershell', {c: 'classes:class', g: 'enums:enum', f: 'functions', i: 'filters', v: 'variables'}],
  julia: ['julia', {n: 'modules:module', s: 'structs:struct', t: 'types', c: 'constants', f: 'functions', m: 'macros'}],
  gdscript: ['gdscript', {c: 'classes:class', s: 'signals', g: 'enums', C: 'constants', v: 'variables', m: 'methods'}],
  haxe: ['haxe', {c: 'classes:class', i: 'interfaces:interface', e: 'enums:enum', t: 'typedefs', m: 'methods', v: 'variables'}],
  meson: ['meson', {P: 'projects', B: 'targets', c: 'custom targets', r: 'run targets', t: 'tests', S: 'subdirs', V: 'variables'}],
  kconfig: ['kconfig', {m: 'menus', c: 'configs', C: 'choices'}],
  org: ['org', {p: 'parts:part', c: 'chapters:chapter', s: 'sections:section', u: 'subsections:subsection', b: 'subsubsections:subsubsection'}],
  robot: ['robot', {t: 'testcases', k: 'keywords', v: 'variables'}],
  bats: ['bats', {t: 'tests'}],
  thrift: ['thrift', {n: 'namespaces', s: 'structs:struct', x: 'exceptions:exception', u: 'unions:union', g: 'enums:enum', v: 'services:service', f: 'functions', t: 'typedefs', C: 'constants'}],
  raku: ['raku', {o: 'modules:module', c: 'classes:class', r: 'roles:role', g: 'grammars:grammar', s: 'subroutines', m: 'methods', t: 'tokens', u: 'rules'}],
}
# as another one
const As = {javascriptreact: 'javascript', typescriptreact: 'typescript', sbt: 'scala', 'terraform-vars': 'terraform',
  jsonc: 'json', json5: 'json', systemd: 'dosini', gitconfig: 'dosini', desktop: 'dosini', cfg: 'dosini', confini: 'dosini', starlark: 'bzl', tiltfile: 'bzl',
  pyrex: 'python', bash: 'sh', ksh: 'sh', docker: 'dockerfile', scss: 'less'}
# kinds langs.ctags adds to languages tagbar knows
const More = {clojure: ['v:variables', 't:types'], php: ['e:enums'], pascal: ['t:types'],
  lisp: ['v:variables', 'm:macros', 'c:constants', 'C:classes', 's:structs', 'G:generics', 'M:methods', 't:types']}
var set = false

# (tagbar's own way to be told: g:tagbar_type_x; yours come first)
export def Kinds()
  var known: dict<any> = tagbar#types#uctags#init({})
  var types: dict<any> = {}
  for line in readfile($VIMZIP .. '/autoload/vimzip/langs.ctags')
    var kind = matchlist(line, '^--kinddef-Vz\(\w\+\)=\(\a\),\(\w\+\),\(\w\+\)')
    if !empty(kind)
      var ft = tolower(kind[1])
      if !has_key(types, ft)
        types[ft] = {ctagstype: 'Vz' .. kind[1], sro: '.', kinds: [], kind2scope: {}}
      endif
      add(types[ft].kinds, kind[2] .. ':' .. kind[4] .. ':0:1')
      types[ft].kind2scope[kind[2]] = kind[3]
    endif
  endfor
  for [ft, own] in items(Own)
    types[ft] = {ctagstype: own[0], sro: ft ==# 'org' ? '""' : '.', kinds: [], kind2scope: {}}
    if ft ==# 'org'
      types[ft].sort = 0
    endif
    for [letter, name] in items(own[1])
      var [group, scope; _] = split(name, ':') + ['']
      add(types[ft].kinds, letter .. ':' .. group .. ':0:1')
      if scope !=# ''
        types[ft].kind2scope[letter] = scope
      endif
    endfor
  endfor
  for [ft, as] in items(As)
    if has_key(types, as)
      types[ft] = types[as]
    elseif has_key(known, as) && !has_key(known, ft)
      var of = known[as]
      types[ft] = {ctagstype: of.ctagstype, sro: get(of, 'sro', '.'), kind2scope: get(of, 'kind2scope', {}), scope2kind: get(of, 'scope2kind', {}),
        kinds: mapnew(of.kinds, (_, k) => join([k.short, k.long, k.fold, k.stl], ':'))}
    endif
  endfor
  for [ft, more] in items(More)
    var of = known[ft]
    types[ft] = {ctagstype: of.ctagstype, sro: get(of, 'sro', '.'), kind2scope: get(of, 'kind2scope', {}), scope2kind: get(of, 'scope2kind', {}),
      kinds: mapnew(of.kinds, (_, k) => join([k.short, k.long, k.fold, k.stl], ':')) + mapnew(more, (_, k) => k .. ':0:1')}
  endfor
  # (in the text's own order)
  for ft in ['rst', 'typst', 'cucumber', 'dockerfile', 'json', 'yaml', 'toml']
    types[ft].sort = 0
  endfor
  for [ft, type] in items(types)
    var name = 'tagbar_type_' .. substitute(ft, '\W', '_', 'g')
    # (reStructuredText's there has the letters of an older ctags: most headings were not shown)
    if (!has_key(known, ft) || has_key(More, ft) || ft =~# '^\%(rst\|haskell\|crystal\)$') && !has_key(g:, name)
      g:[name] = type
    endif
  endfor
  set = true
enddef

# with the outline open, in a file it has nothing for: it says so
export def None()
  if !set || !exists('t:tagbar_buf_name') || &buftype !=# '' || &previewwindow || &diff
    return
  endif
  var win = bufwinid(t:tagbar_buf_name)
  var file = expand('%:p')
  var types = tagbar#inspect('known_types')
  var ft = matchstr(&filetype, '^[^.]*')
  if win < 0 || type(types) != v:t_dict
    return
  elseif file !=# '' && filereadable(file) && ft !=# '' && (has_key(types, ft) || has_key(g:, 'tagbar_type_' .. ft))
    # (back from one without: tagbar draws only for a file other than the last)
    if getbufline(winbufnr(win), 1)[0] =~# '^" No outline'
      tagbar#ForceUpdate()
    endif
    return
  endif
  tagbar#state#set_current_file({})
  var buf = winbufnr(win)
  setbufvar(buf, '&modifiable', 1)
  silent deletebufline(buf, 1, '$')
  setbufline(buf, 1, '" No outline: ' .. (file ==# '' ? 'a file without a name' : !filereadable(file) ? 'not saved yet' : 'a kind of file without one'))
  setbufvar(buf, '&modifiable', 0)
enddef
