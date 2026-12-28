vim9script
# Colors for the languages vim has a file type for and no syntax file: they opened all in one color. The
# languages are in langs.colors: comments, strings, keywords, types, constants and what else is theirs.
const File = expand('<sfile>:p:h') .. '/langs.colors'

# what a flag stands for: a match and its color
const Match: dict<list<string>> = {
  T: ['\<\u\w*\>', 'Type'],
  A: ['@\h[[:alnum:]_.]*', 'PreProc'],
  '@': ['@\h[[:alnum:]_-]*', 'PreProc'],
  S: ['\%(^\|[^:[:alnum:]_]\)\zs:\%(\h[[:alnum:]_-]*[?!]\=\|"[^"]*"\)', 'Constant'],
  ':': [':\zs\h\w*', 'Type'],
  K: ['^\s*\zs"\=\h[[:alnum:]_.-]*"\=\ze\s*[:=]\%([:=]\)\@!', 'Identifier'],
  P: ['^\s*\zs#\s*\h\w*', 'PreProc'],
  '$': ['\$\%(\h\w*\|\d\+\)', 'Identifier'],
  '%': ['%[[:alnum:]_.$-]\+', 'Identifier'],
  '#': ['^\s*\zs#[[:alnum:]_-]\+', 'PreProc'],
  '!': ['![[:alnum:]_.]\+', 'Type'],
  '**': ['\*\*\h\w*', 'PreProc'],
  '\name': ['\\\h[[:alnum:]_-]*', 'Constant'],
  '~name': ['\~\h\w*', 'Identifier'],
  '#name': ['#\h\w*', 'PreProc'],
  '%name': ['%\h[[:alnum:]_-]*', 'Constant'],
  '?name': ['[?$]\h[[:alnum:]_-]*', 'Identifier'],
  '^name': ['\^\h\w*', 'Constant'],
  '_name': ['\<_\h\w*', 'Identifier'],
  '!name': ['![[:alnum:]_]\+', 'PreProc'],
  '.name': ['^\s*\zs\.\%(end \)\=\h[[:alnum:]_-]*', 'PreProc'],
  "'name": ['''\h[[:alnum:]_-]*', 'Constant'],
  'name:': ['\<\h[[:alnum:]_?!-]*:', 'Identifier'],
  '<name>': ['<[^<>]*>', 'Function'],
  '<uri>': ['<[^<>[:blank:]]*>', 'String'],
  pfx: ['\<[[:alpha:]_][[:alnum:]_-]*\ze:[[:alnum:]_]', 'Type'],
  '[name]': ['^\s*\zs\[[^\]]*\]', 'PreProc'],
  '#[': ['#!\=\[[^\]]*\]', 'PreProc'],
  '#|': ['^\s*\zs#|.*$', 'String'],
  '@[': ['@\[[^\]]*\]', 'PreProc'],
  '@"': ['@"[^"]*"', 'String'],
  '{:': ['{:\h[^}]*}', 'PreProc'],
  '{attr}': ['{[^{}]*}', 'PreProc'],
  '::': ['::\s*\h\w*', 'PreProc'],
  '{}': ['{[^{}]*}', 'Special'],
  '{{': ['{{[^{}]*}}', 'Identifier'],
  '{': ['{[^{}]*}', 'Identifier'],
  '{%': ['{%.\{-}%}', 'PreProc'],
  '$(': ['\$(\h[^()]*)', 'Identifier'],
  '&': ['&\h\w*', 'Identifier'],
  '@{': ['[@#[~]]\%([^{@#[~]]*{[^}]*}\|\w\+\)', 'Function'],
  '%{': ['%\+{[^}]*}', 'Special'],
  '%x%': ['%[[:alnum:]_.]\+%', 'Identifier'],
  '%%': ['%%{\=\|}%%', 'PreProc'],
  '%addr': ['%[IQM][XBWDL]\=[0-9.]\+', 'Constant'],
  '%logos': ['%\h\w*', 'PreProc'],
  '#color': ['\[\w*#\w\+\]\|#\x\{6}\>', 'Constant'],
  '?': ['\w\@<!?\%(\\\%(x{\=\x\+}\=\|.\)\|[^\\[:blank:]]\)', 'Character'],
  '<spec>': ['<\h\w*\%({[^{}]*}\)\=>', 'PreProc'],
  '<tag>': ['</\=\h[[:alnum:]:-]*\|/\=>', 'Tag'],
  '<#tag>': ['</\=[#@][[:alpha:].]\+[^>]*>', 'PreProc'],
  hdr: ['^\u[[:alnum:]-]*\ze:', 'Identifier'],
  runes: ['[|$%:.;^~=?!+/\\<>-]\{2}\ze[[:blank:](]', 'Statement'],
  smt: ['#[xb]\x\+', 'Number'],
  hexbytes: ['{\s*\%(\x\x\|??\|\~\x\x\|(\)[[:xdigit:][:blank:]?~|()[\]-]*}', 'String'],
}
# (more than one match, or a region)
const More: dict<list<string>> = {
  '#scm': ['syn match vzSpecial /#[(''`]\=[[:alnum:]:!?-]\+/', 'syn match vzNumber /[a-g]\@<=[''",]\+\|\<[a-g]\%(is\|es\)\=[''",]*\d\+\.*\>/'],
  lsmali: ['syn match vzType /L[[:alnum:]_\/$-]\+;/', 'syn match vzIdentifier /\<[vp]\d\+\>/', 'syn match vzConstant /^\s*:\w\+/'],
  robot: ['syn match vzPreProc /^\*\+.*$/', 'syn match vzFunction /^\S.*$/ contains=vzIdentifier,vzPreProc', 'syn match vzIdentifier /[$@&%]{[^}]*}/', 'syn match vzStatement /\[\u\w*\]/',
    'syn match vzComment /\%(^\|\s\)#.*$/', 'syn match vzStatement /\<\%(FOR\|IN\|IN RANGE\|END\|IF\|ELSE\|ELSE IF\|WHILE\|TRY\|EXCEPT\|FINALLY\|RETURN\|BREAK\|CONTINUE\|VAR\)\>/',
    'syn match vzStatement /^\%(Library\|Resource\|Variables\|Documentation\|Suite Setup\|Suite Teardown\|Test Setup\|Test Teardown\|Test Template\|Test Tags\|Metadata\)\>/'],
  gcode: ['syn match vzStatement /\c\<[GMT]\d\+\%(\.\d\+\)\=/', 'syn match vzIdentifier /\c\<[XYZABCIJKRUVW]\ze[-+0-9.#[]/', 'syn match vzType /\c\<[FSEPQHDL]\ze[-+0-9.#[]/',
    'syn match vzPreProc /\c^\s*N\d\+\|^\s*O\d\+/', 'syn match vzIdentifier /#\d\+/'],
  jcl: ['syn match vzString /^[^\/].*$/', 'syn match vzFunction /^\/\/[[:alnum:]@#$.]\+/', 'syn match vzPreProc /^\/\*.*$/'],
  '%pkg': ['syn match vzPreProc /^%.*$/', 'syn match vzFunction /^[@-][[:alnum:]_ -]\+$/', 'syn match vzIdentifier /\s\zs--[[:alnum:]-]\+/'],
  llvm: ['syn match vzIdentifier /%\%([-[:alnum:]$._]\+\|"[^"]*"\)/', 'syn match vzFunction /@\%([-[:alnum:]$._]\+\|"[^"]*"\)/', 'syn match vzPreProc /[!#]\%([-[:alnum:]$._]\+\)/',
    'syn match vzConstant /^[-[:alnum:]$._]\+:/', 'syn match vzType /\<i\d\+\>/'],
  mako: ['syn region vzComment start=/<%doc>/ end=/<\/%doc>/ containedin=ALLBUT,vzComment,vzBlockComment', 'syn region vzTemplate matchgroup=vzPreProc start=/<%!\=\ze\_s/ end=/%>/ contains=vzString,vzNumber,vzStatement', 'syn match vzPreProc /^\s*%[^%].*$/ containedin=ALLBUT,vzComment,vzBlockComment',
    'syn match vzPreProc /<\/\=%\h[^>]*>/ containedin=ALLBUT,vzComment,vzBlockComment'],
  pug: ['syn match vzTag /^\s*\zs[[:alpha:]][[:alnum:]:-]*/', 'syn match vzType /[[:alnum:])]\@<=\.[[:alnum:]_-]\+\|^\s*\zs\.[[:alnum:]_-]\+/', 'syn match vzConstant /[[:alnum:]]\@<=#[[:alnum:]_-]\+\|^\s*\zs#[[:alnum:]_-]\+/',
    'syn match vzIdentifier /[[:alnum:]_:@.-]\+\ze!\=="/', 'syn match vzFunction /^\s*\zs+[[:alnum:]_-]\+/'],
  slim: ['syn match vzTag /^\s*\zs[[:alpha:]][[:alnum:]:-]*/', 'syn match vzType /[[:alnum:]]\@<=\.[[:alnum:]_-]\+\|^\s*\zs\.[[:alnum:]_-]\+/', 'syn match vzConstant /[[:alnum:]]\@<=#[[:alnum:]_-]\+\|^\s*\zs#[[:alnum:]_-]\+/',
    'syn match vzIdentifier /[[:alnum:]_:@-]\+\ze=["''[:alnum:]@]/', 'syn match vzPreProc /^\s*\zs\%(-\|==\=\)/'],
  ink: ['syn match vzFunction /^\s*=\+.*$/', 'syn match vzStatement /^\s*[*+-][*+ -]*/', 'syn match vzPreProc /->\s*[[:alnum:]_.]*\|<-\s*[[:alnum:]_.]*/', 'syn match vzPreProc /^\s*\~/', 'syn match vzSpecial /{[^{}]*}/',
    'syn match vzConstant /#.*$/'],
  textile: ['syn match vzStatement /^\%(h[1-6]\|bq\|fn\d\+\|bc\|pre\|p\|notextile\|table\)\%([({[][^.]*\)\=\.\.\=\s.*$/', 'syn match vzPreProc /^\s*[*#]\+\ze\s/', 'syn match vzString /"[^"]\+":\S\+/',
    'syn match vzType /\%(^\|\s\)\*\S[^*]*\*/', 'syn match vzConstant /\%(^\|\s\)_\S[^_]*_/', 'syn match vzSpecial /@[^@]\+@/', 'syn match vzIdentifier /![^![:blank:]]\+!/'],
  webvtt: ['syn match vzNumber /\%(\d\+:\)\=\d\d:\d\d\.\d\{3}/', 'syn match vzPreProc /-->.*$/ contains=vzNumber', 'syn match vzTag /<[^>]*>/', 'syn region vzComment start=/^NOTE\>/ end=/^\s*$/'],
  '#vtl': ['syn match vzPreProc /#{\=@\=\%(set\|if\|elseif\|else\|end\|foreach\|include\|parse\|macro\|stop\|break\|evaluate\|define\|\h\w*\ze(\)}\=/ containedin=ALLBUT,vzComment,vzBlockComment',
    'syn match vzIdentifier /\$!\={\=\h[[:alnum:]_.]*}\=/ containedin=ALLBUT,vzComment,vzBlockComment'],
  isa: ['syn region vzString start=/\\<open>/ end=/\\<close>/ contains=vzString'],
  ls: ['syn region vzString start=/<\[/ end=/\]>/', 'syn match vzString /\%([[:blank:](,]\)\@1<=\\[^[:blank:],;)}\]]\+/', 'syn match vzString /\/\/[^[:blank:]][^\/]*\/\/[gimy]*/'],
  norg: ['syn match vzStatement /^\s*\*\+ .*$/', 'syn match vzPreProc /^\s*[-\~>]\+ /', 'syn match vzPreProc /^\s*[@#.]\h\w*.*$/', 'syn region vzString matchgroup=vzPreProc start=/^\s*@code\>.*$/ end=/^\s*@end\>/',
    'syn match vzType /\%(^\|\s\)\zs\*\S[^*]*\*/', 'syn match vzConstant /\%(^\|\s\)\zs\/\S[^\/]*\//', 'syn match vzString /`[^`]\+`/', 'syn match vzIdentifier /{[^{}]*}\%(\[[^]]*\]\)\=/'],
  djot: ['syn match vzStatement /^#\+ .*$/', 'syn match vzPreProc /^\s*\%([-*+:>]\|\d\+[.)]\) /', 'syn region vzString start=/^\s*\z(```\+\|\~\~\~\+\)/ end=/^\s*\z1/', 'syn match vzString /`[^`]\+`/', 'syn match vzPreProc /^\s*:::.*$/',
    'syn match vzType /\%(^\|\s\)\zs\*\S[^*]*\*/', 'syn match vzConstant /\%(^\|\s\)\zs_\S[^_]*_/', 'syn match vzIdentifier /!\=\[[^]]*\]\%(([^)]*)\|\[[^]]*\]\)/', 'syn region vzComment start=/{%/ end=/%}/', 'syn match vzSpecial /{[^{}%]*}/'],
  logcheck: ['syn match vzSpecial /\\./', 'syn match vzString /\[[^]]*\]/', 'syn match vzStatement /[$^|()?*+]/'],
  pem: ['syn match vzString /^[[:alnum:]+\/=]\+$/', 'syn match vzPreProc /^-----.*-----$/', 'syn match vzIdentifier /^[[:alnum:]-]\+\ze:/'],
  tal: ['syn match vzString /"[^[:blank:]]\+/', 'syn match vzFunction /@\S\+/', 'syn match vzPreProc /\%(^\|\s\)\zs[%|$~][^[:blank:]{]\+/', 'syn match vzIdentifier /\%(^\|\s\)\zs[;:,.&_\/?!-]\S\+/',
    'syn match vzStatement /\<\%(BRK\|INC\|POP\|NIP\|SWP\|ROT\|DUP\|OVR\|EQU\|NEQ\|GTH\|LTH\|JMP\|JCN\|JSR\|STH\|LDZ\|STZ\|LDR\|STR\|LDA\|STA\|DEI\|DEO\|ADD\|SUB\|MUL\|DIV\|AND\|ORA\|EOR\|SFT\|LIT\|JCI\|JMI\|JSI\)[2kr]*\>/',
    'syn match vzNumber /#\x\+/'],
  ledger: ['syn match vzNumber /^\d\{4}[-\/.]\d\+[-\/.]\d\+/', 'syn match vzIdentifier /^\s\+\zs[*!]\=\s*\a[^;]\{-}\ze\%(\s\{2,}\|\t\|$\)/', 'syn match vzComment /^[#%|*].*$/', 'syn region vzComment start=/^comment\>/ end=/^end comment\>/'],
  epp: ['syn region vzTemplate matchgroup=vzPreProc start=/<%-\==\=#\@!/ end=/-\=%>/ contains=vzString,vzNumber,vzStatement,vzIdentifier'],
  '~s': ['syn region vzString start=/\~\a\+\z(["''|\/]\)/ skip=/\\./ end=/\z1\a*/ contains=vzInner', 'syn region vzString start=/\~\a\+(/ skip=/\\./ end=/)\a*/ contains=vzInner',
    'syn region vzString start=/\~\a\+\[/ skip=/\\./ end=/\]\a*/ contains=vzInner', 'syn region vzString start=/\~\a\+{/ skip=/\\./ end=/}\a*/ contains=vzInner',
    'syn region vzString start=/\~\a\+</ skip=/\\./ end=/>\a*/ contains=vzInner', 'syn region vzString start=/\~\a\+\z("""\|''''''\)/ end=/^\s*\z1\a*/ contains=vzInner'],
  '<<-': ['syn region vzString matchgroup=vzPreProc start=/<<-''\=\z(\h\w*\)''\=/ end=/^\s*\z1\>/ contains=vzInner'],
  '~/': ['syn match vzString /\~\/\%([^\/\\*]\|\\.\)\%([^\/\\]\|\\.\)*\/[gimsu]*/'],
  rem: ['syn region vzComment start=/^\s*Rem\>/ end=/^\s*End\s*Rem\>/'],
  '<%': ['syn region vzTemplate matchgroup=vzPreProc start=/<%[=:#@$]\=/ end=/%>/ contains=vzString,vzNumber,vzStatement containedin=ALLBUT,vzComment,vzBlockComment,vzTemplate'],
  inline: ['syn region vzSpecial start=/^\s*C{/ end=/}C/'],
}
# where a string takes code in, and how that ends
const Inner = {'#{': ['#{', '}'], '${': ['${', '}'], '\(': ['\\(', ')'], '\{': ['\\{', '}'], '%(': ['%(', ')'], '%{': ['%\+{', '}'], '{{': ['{{', '}}']}
const Close = {'/*': '\*/', '(*': '\*)', '{-': '-}', '#[': '\]#', '--[[': '\]\]', '#|': '|#', '###': '###', '#<': '>#', '/-': '-/', '%{': '%}', '[-': '-\]', '/!': '$', '<#--': '-->', '#*': '\*#', "/'": "'/", '<#': '#>',
  '<%--': '--%>', '{{--': '--}}', '-*': '\*-', ';/': '/;', '[': '\]', '{': '}', 'OBTW': 'TLDR', '{#': '#}', '{{#': '#}}', '<%#': '%>', '<%!--': '--%>', '{!--': '--}', '{{!': '}}', '(': ')', '#{': '#}'}
const Ends = {'@"': '"', '$"': '"', '$"""': '"""', '[[': '\]\]', '{{': '}}', '[{': '}\]', '{|': '|}', '{"': '"}', 'r"': '"', "r'": "'", 'r#"': '"#', 'm%"': '"%', '{': '}', '|': '|', "''": "''", '|||': '|||', '‹': '›'}

var all: dict<list<string>> = {}
def Language(name: string): list<string>
  if empty(all)
    var at = ''
    for l in readfile(File)
      if l =~ '^\h'
        at = l
        all[at] = []
      elseif l[0] ==# ' '
        add(all[at], l[1 :])
      endif
    endfor
  endif
  return get(all, name, [])
enddef

def Words(group: string, words: string)
  var plain: list<string> = []
  for w in split(words)
    if w =~ '^[[:alnum:]_-]\+[?!]\=$' && w !~? '^\%(contained\|containedin\|contains\|nextgroup\|transparent\|skipwhite\|skipempty\|skipnl\|conceal\|cchar\|display\|fold\|extend\|concealends\)$'
      add(plain, w)
    else
      # (a word that is also an option of :syntax, or has other signs)
      execute 'syn match vz' .. group .. ' /' .. (w[0] =~ '\w' ? '\<' : '') .. '\V' .. escape(w, '/\') .. '\m' .. (w[-1] =~ '\w' ? '\>' : '') .. '/'
    endif
  endfor
  if !empty(plain)
    execute 'syn keyword vz' .. group join(plain)
  endif
enddef

export def Set(name: string)
  var lines = Language(name)
  if empty(lines)
    return
  endif
  var of: dict<string> = {}
  for l in lines
    of[l[0]] = l[2 :]
  endfor
  var flags = split(get(of, 'f', ''))
  if index(flags, 'H') >= 0
    # (a template: HTML with its own in it)
    runtime! syntax/html.vim
    unlet! b:current_syntax
  endif
  var html = index(flags, 'H') >= 0
  var within = html ? ' containedin=ALLBUT,vzComment,vzBlockComment' : ''
  execute 'syn case' (index(flags, 'I') >= 0 ? 'ignore' : 'match')
  execute 'syn iskeyword @,48-57,_,192-255' .. (index(flags, '-') >= 0 ? ',-,?,!,*' : name =~# '^\%(elixir\|crystal\)$' ? ',?,!' : '')

  # numbers and names, below all else
  if !html
    syn match vzFunction /\<\h[[:alnum:]_?!]*\ze(/
    syn match vzNumber /\<\%(0[xX][[:xdigit:]_]\+\|0[bB][01_]\+\|0[oO][0-7_]\+\|\d[[:digit:]_]*\%(\.\d[[:digit:]_]*\)\=\%([eE][-+]\=\d\+\)\=\)\%([a-zA-Z%]\w*\)\=/
  endif
  for f in flags
    if has_key(Match, f)
      execute 'syn match vz' .. Match[f][1] .. ' /' .. escape(Match[f][0], '/') .. '/' .. within
    endif
    for more in get(More, f, [])
      execute more
    endfor
    if html && has_key(Inner, f)
      execute 'syn region vzIdentifier start=/' .. escape(Inner[f][0], '/$') .. '/ end=/' .. Inner[f][1] .. '/ oneline' .. within
    endif
  endfor
  if !html
    Words('Statement', get(of, 'k', ''))
    Words('Type', get(of, 't', ''))
    Words('Constant', get(of, 'l', ''))
    # (what a "def", "fn" or "class" names)
    syn match vzFunction /\%(\<\%(def[pn]\=\|defmacrop\=\|fn\|func\|fun\|function\|proc\|procedure\|method\|macro\|sub\|rule\|operation\|theorem\|lemma\)\s\+\)\@<=\h[[:alnum:]_.?!-]*/
  endif

  var signs = split(get(of, 'c', ''))
  # (a string's end in one line, unless the language lets it go on)
  var multi = index(flags, 'M') >= 0
  for s in sort(split(html ? '' : get(of, 's', '')), (a, b) => strlen(a) - strlen(b))
    if s ==# 'c'
      syn match vzCharacter /'\%([^\\']\|\\\%(x\x\+\|u{\=\x\+}\=\|\d\+\|.\)\)'/
    elseif s ==# 'mq'
      # (a ' after a value transposes)
      syn match vzString /[[:alnum:]_)\]}'.]\@1<!'\%([^']\|''\)*'/
    elseif s ==# '/re/'
      syn match vzString /\%([=(,!~&|]\s*\|^\s*\)\@<=\/\%([^\/\\]\|\\.\)\+\/[a-z]*/
    else
      var long = strlen(s) > 1 || s ==# '{' || s ==# '|'
      var end = get(Ends, s, escape(s, '/'))
      var skip = s ==# '@"' ? ' skip=/""/' : (s ==# '"' || s ==# '$"' || s ==# "'" || s ==# '"""' || s ==# "'''") && name !~# '^\%(vb\|brs\|bri\%(ght\|er\)script\|iecst\|sqf\|jcl\|puppetx\)$' ? ' skip=/\\./' : ''
      execute 'syn region vzString start=/' .. escape(s, '/[*') .. '/' .. skip .. ' end=/' .. end .. '/' .. (long || multi || s ==# '`' ? '' : ' oneline') .. (s =~# '^\%(@"\|r["'']\)' ? ' contains=@Spell' : ' contains=vzSpecial,vzInner,@Spell')
    endif
  endfor
  for f in flags
    if has_key(Inner, f) && !html
      execute 'syn region vzInner matchgroup=vzSpecial start=/' .. escape(Inner[f][0], '/$') .. '/ end=/' .. Inner[f][1] .. '/ contained contains=vzString,vzNumber,vzConstant,vzStatement,vzFunction,vzType,vzInner'
    endif
  endfor
  syn match vzSpecial /\\\%(x\x\{1,2}\|u{\=\x\+}\=\|\o\{1,3}\|[abefnrstv0"'`\\$#]\)/ contained

  # (gcc: by the sign to the line's end if there is one, unless vim's own settings say which)
  if &l:commentstring ==# &g:commentstring && !get(b:, 'did_ftplugin', 0) || &l:commentstring ==# '/*%s*/'
    var line = copy(signs)->filter((_, c) => !has_key(Close, c) || c ==# '%' || c ==# '#')
    &l:commentstring = !empty(line) ? line[0] .. ' %s' : empty(signs) ? (name ==# 'robot' ? '# %s' : '') : signs[0] .. ' %s ' .. substitute(Close[signs[0]], '\\', '', 'g')
  endif

  # comments last: they win over all that begins where they do (the longer sign after the shorter)
  for c in sort(copy(signs), (a, b) => strlen(a) - strlen(b))
    if has_key(Close, c) && c !=# '#' && !(c ==# '%{' && name !~# '^\%(lilypond\|octave\)$')
      execute 'syn region vzBlockComment start=/' .. escape(c, '/[*') .. (c ==# '(*' ? ')\@!' : c ==# '(' ? '\_s\@=' : '') .. '/ end=/' .. escape(Close[c], '/') .. '/ contains=@Spell' .. (c =~ '^\%((\*\=\|{-\|#\[\|/-\)$' || c ==# '/*' && name =~# '^\%(tiger\|hylo\|wgsl\|v\|odin\)$' ? ',vzBlockComment' : '') .. within
    elseif c ==# '#' && index(split(get(of, 'f', '')), 'P') < 0 || c ==# '%' || c ==# '!' || c ==# "'"
      execute 'syn match vzComment /\%(^\|[[:blank:](),;{}]\)\@1<=' .. c .. '.*$/ contains=@Spell' .. within
    else
      execute 'syn match vzComment /' .. (c ==# '//' ? ':\@1<!' : '') .. escape(c, '/[*\') .. '.*$/ contains=@Spell' .. within
    endif
  endfor
  for g in ['Comment', 'String', 'Character', 'Statement', 'Type', 'Constant', 'Number', 'Function', 'Identifier', 'PreProc', 'Special', 'Tag']
    execute 'hi def link vz' .. g g
  endfor
  hi def link vzBlockComment Comment
  syn sync minlines=200
  b:current_syntax = name
enddef
