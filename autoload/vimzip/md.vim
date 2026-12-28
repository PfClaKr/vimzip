vim9script
# The Markdown preview's layout (see s:MdPreview in vimrc): a file's lines in, the preview's lines,
# their marks and the line each source line is at out. Compiled: a 3600 line file took over a second
# at each update. Read as CommonMark and GitHub's additions have it.
# HTML's names of characters: those of 160 to 255 in order, then others with their number
const latin =<< trim END
  nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr deg plusmn sup2 sup3
  acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest Agrave Aacute Acirc Atilde Auml
  Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde
  Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig agrave aacute acirc atilde auml aring aelig
  ccedil egrave eacute ecirc euml igrave iacute icirc iuml eth ntilde ograve oacute ocirc otilde ouml divide
  oslash ugrave uacute ucirc uuml yacute thorn yuml
END
const others =<< trim END
  Alpha 913 Beta 914 Chi 935 Dagger 8225 Delta 916 Epsilon 917 Eta 919 Gamma 915 Iota 921 Kappa 922
  Lambda 923 Mu 924 Nu 925 OElig 338 Omega 937 Omicron 927 Phi 934 Pi 928 Prime 8243 Psi 936 Rho 929
  Scaron 352 Sigma 931 Tau 932 Theta 920 Upsilon 933 Xi 926 Yuml 376 Zeta 918 alefsym 8501 alpha 945 amp 38
  and 8743 ang 8736 asymp 8776 bdquo 8222 beta 946 bull 8226 cap 8745 chi 967 circ 710 clubs 9827 cong 8773
  crarr 8629 cup 8746 dArr 8659 dagger 8224 darr 8595 delta 948 diams 9830 empty 8709 emsp 8195 ensp 8194
  epsilon 949 equiv 8801 eta 951 euro 8364 exist 8707 fnof 402 forall 8704 frasl 8260 gamma 947 ge 8805
  gt 62 hArr 8660 harr 8596 hearts 9829 hellip 8230 image 8465 infin 8734 int 8747 iota 953 isin 8712
  kappa 954 lArr 8656 lambda 955 lang 9001 larr 8592 lceil 8968 ldquo 8220 le 8804 lfloor 8970 lowast 8727
  loz 9674 lrm 8206 lsaquo 8249 lsquo 8216 lt 60 mdash 8212 minus 8722 mu 956 nabla 8711 ndash 8211 ne 8800
  ni 8715 notin 8713 nsub 8836 nu 957 oelig 339 oline 8254 omega 969 omicron 959 oplus 8853 or 8744
  otimes 8855 part 8706 permil 8240 perp 8869 phi 966 pi 960 piv 982 prime 8242 prod 8719 prop 8733 psi 968
  quot 34 rArr 8658 radic 8730 rang 9002 rarr 8594 rceil 8969 rdquo 8221 real 8476 rfloor 8971 rho 961
  rlm 8207 rsaquo 8250 rsquo 8217 sbquo 8218 scaron 353 sdot 8901 sigma 963 sigmaf 962 sim 8764 spades 9824
  sub 8834 sube 8838 sum 8721 sup 8835 supe 8839 tau 964 there4 8756 theta 952 thetasym 977 thinsp 8201
  tilde 732 trade 8482 uArr 8657 uarr 8593 upsih 978 upsilon 965 weierp 8472 xi 958 zeta 950 zwj 8205
  zwnj 8204 apos 39 check 10003 cross 10007 star 9734 starf 9733 phone 9742 lbrace 123 rbrace 125 lbrack 91
  rbrack 93 lpar 40 rpar 41 lsqb 91 rsqb 93 lcub 123 rcub 125 num 35 ast 42 lowbar 95 grave 96 vert 124
  verbar 124 bsol 92 sol 47 colon 58 semi 59 comma 44 period 46 excl 33 quest 63 dollar 36 percnt 37
  commat 64 equals 61 plus 43 Hat 94 Tab 32 NewLine 32 half 189 numsp 8199 puncsp 8200 hairsp 8202
  nearr 8599 searr 8600 swarr 8601 nwarr 8598 rarrw 8605 square 9633 squ 9633 bigstar 9733 checkmark 10003
  triangleright 9657 rtrif 9656 copysr 8471 inodot 305 zwsp 8203
END
def Entities(): dict<string>
  var all: dict<string> = {}
  var n = 160
  for name in split(join(latin))
    all[name] = nr2char(n)
    n += 1
  endfor
  var words = split(join(others))
  for k in range(0, len(words) - 1, 2)
    all[words[k]] = nr2char(str2nr(words[k + 1]))
  endfor
  # (a soft hyphen and a space of no width: not seen; a space that does not break: a space here)
  for name in ['shy', 'zwsp', 'zwnj', 'zwj', 'lrm', 'rlm']
    all[name] = ''
  endfor
  all.nbsp = ' '
  return all
enddef
const entities = Entities()

def Cap(s: string, chars: number): string
  return strlen(s) <= chars ? s : strcharpart(s, 0, chars) .. ' …'
enddef

# GitHub's names of emoji, the ones most written
const faces =<< trim END
  smile 😄 smiley 😃 grinning 😀 joy 😂 wink 😉 heart_eyes 😍 sunglasses 😎 thinking 🤔 cry 😢 sob 😭
  sweat_smile 😅 scream 😱 angry 😠 sleeping 😴 heart ❤️ broken_heart 💔 sparkling_heart 💖 green_heart 💚
  blue_heart 💙 yellow_heart 💛 purple_heart 💜 +1 👍 thumbsup 👍 -1 👎 thumbsdown 👎 clap 👏 wave 👋 ok_hand 👌
  pray 🙏 muscle 💪 raised_hands 🙌 point_right 👉 point_left 👈 point_up ☝️ point_down 👇 eyes 👀 rocket 🚀
  tada 🎉 confetti_ball 🎊 sparkles ✨ star ⭐ star2 🌟 fire 🔥 boom 💥 zap ⚡ bulb 💡 bug 🐛 warning ⚠️ x ❌
  white_check_mark ✅ heavy_check_mark ✔️ ballot_box_with_check ☑️ negative_squared_cross_mark ❎
  exclamation ❗ question ❓ no_entry ⛔ no_entry_sign 🚫 construction 🚧 rotating_light 🚨 lock 🔒 unlock 🔓
  key 🔑 wrench 🔧 hammer 🔨 hammer_and_wrench 🛠️ gear ⚙️ package 📦 memo 📝 pencil 📝 pencil2 ✏️ book 📖
  books 📚 bookmark 🔖 bookmark_tabs 📑 clipboard 📋 page_facing_up 📄 file_folder 📁 open_file_folder 📂
  link 🔗 mag 🔍 mag_right 🔎 computer 💻 desktop_computer 🖥️ iphone 📱 electric_plug 🔌 battery 🔋 hourglass ⌛
  alarm_clock ⏰ calendar 📆 chart_with_upwards_trend 📈 chart_with_downwards_trend 📉 bar_chart 📊 art 🎨
  recycle ♻️ arrow_up ⬆️ arrow_down ⬇️ arrow_right ➡️ arrow_left ⬅️ arrows_counterclockwise 🔄
  heavy_plus_sign ➕ heavy_minus_sign ➖ white_circle ⚪ red_circle 🔴 large_blue_circle 🔵 green_circle 🟢
  yellow_circle 🟡 information_source ℹ️ speech_balloon 💬 email 📧 envelope ✉️ mailbox 📫 bell 🔔 mega 📣
  loudspeaker 📢 globe_with_meridians 🌐 earth_americas 🌎 earth_asia 🌏 earth_africa 🌍 whale 🐳 whale2 🐋
  snake 🐍 penguin 🐧 octocat 🐙 cat 🐱 dog 🐶 robot 🤖 ghost 👻 coffee ☕ beer 🍺 beers 🍻 pizza 🍕 cake 🍰 gift 🎁
  trophy 🏆 dart 🎯 video_game 🎮 movie_camera 🎥 camera 📷 test_tube 🧪 alembic ⚗️ microscope 🔬 label 🏷️
  pushpin 📌 round_pushpin 📍 triangular_flag_on_post 🚩 checkered_flag 🏁 wastebasket 🗑️ truck 🚚
  ambulance 🚑 building_construction 🏗️ house 🏠 busts_in_silhouette 👥 bust_in_silhouette 👤 shield 🛡️
  mute 🔇 seedling 🌱 deciduous_tree 🌳 sunny ☀️ cloud ☁️ snowflake ❄️ rainbow 🌈 ocean 🌊 moneybag 💰
  dollar 💵 gem 💎 crown 👑 100 💯
END
def Emoji(): dict<string>
  var all: dict<string> = {}
  var words = split(join(faces))
  for k in range(0, len(words) - 1, 2)
    all[words[k]] = words[k + 1]
  endfor
  return all
enddef
const emoji = Emoji()

# what a reference ([text][name], [name]) stands for, and a footnote's number ([^name]), in the file shown
var refs: dict<string> = {}
var notes: dict<number> = {}

def Label(s: string): string
  return tolower(trim(substitute(s, '\_s\+', ' ', 'g')))
enddef

def Char(name: string): string
  if name[0] != '#'
    return get(entities, name, '')
  endif
  var n = name[1] ==? 'x' ? str2nr(name[2 :], 16) : str2nr(name[1 :])
  return n <= 0 || n > 0x10ffff || n >= 0xd800 && n < 0xe000 ? '�' : n == 160 ? ' ' : nr2char(n)
enddef
# text with its HTML names (&lt;) as what they mean
def Plain(s: string): string
  return s !~ '&' ? s : substitute(s, '&\(\a\w*\|#\d\{1,7}\|#[xX]\x\{1,6}\);',
    (m) => m[1][0] != '#' && !has_key(entities, m[1]) ? m[0] : Char(m[1]), 'g')
enddef

# 0 a blank (or the text's end), 1 punctuation, 2 a letter: what a * or _ is beside
def Kind(ch: string): number
  return ch == '' || ch =~ '^\_s' || index([160, 8239, 12288], char2nr(ch)) >= 0 ? 0
    : ch =~ '^[!-/:-@[-`{-~]' || char2nr(ch) > 127 && charclass(ch) == 1 ? 1 : 2
enddef

const place = '\%(<[^<>\n]*>\|\%([^ \t\n()\\<]\|\\\_.\)\%([^ \t\n()\\]\|\\\_.\|(\%([^ \t\n()\\]\|\\\_.\|([^ \t\n()]*)\)*)\)*\|(\%([^ \t\n()\\]\|\\\_.\)*)\)'
const title = '\%("\%([^"\\]\|\\\_.\)*"\|''\%([^''\\]\|\\\_.\)*''\|(\%([^()\\]\|\\\_.\)*)\)'
const tail = '^(\_s*\(' .. place .. '\)\=\%(\_s\+' .. title .. '\)\=\_s*)'
const attr = '\_s\+[[:alpha:]_:][[:alnum:]_.:-]*\%(\_s*=\_s*\%("[^"]*"\|''[^'']*''\|[^ \t\n"''=<>`]\+\)\)\='
const tag = '^\%(<\a[[:alnum:]-]*\%(' .. attr .. '\)*\_s*/\=>\|</\a[[:alnum:]-]*\_s*>\|<!--\_.\{-}-->\|<?\_.\{-}?>\|<!\a\_[^>]*>\|<!\[CDATA\[\_.\{-}\]\]>\)'
const kinds = {a: 'link', b: 'bold', strong: 'bold', i: 'italic', em: 'italic', cite: 'italic', var: 'italic', dfn: 'italic',
  s: 'strike', del: 'strike', strike: 'strike', kbd: 'code', code: 'code', samp: 'code', tt: 'code'}

def ImgLabel(t: string): string
  var alt = matchstr(t, '\c\<alt\s*=\s*\%("\zs[^"]*\ze"\|''\zs[^'']*\ze''\)')
  alt = alt =~ '\S' ? alt : fnamemodify(matchstr(t, '\c\<src\s*=\s*["'']\=\zs[^"'' >?#]*'), ':t')
  return '▣ ' .. Plain(substitute(alt, '\n', ' ', 'g'))
enddef

# the marks of the *, _ and ~ from that one on, as CommonMark pairs them: each [its piece, the
# character, how many, may open, may close, how many at first]
def Pair(runs: list<list<any>>, from: number, out: list<string>, marks: list<list<any>>)
  var k = from
  var low: dict<number> = {}
  while k < len(runs)
    var close = runs[k]
    if !close[4]
      k += 1
      continue
    endif
    var key = close[1] .. close[5] % 3 .. (close[3] ? 'o' : '') .. (close[1] == '~' ? close[2] : 0)
    var least = get(low, key, from)
    var o = k - 1
    while o >= least
      var r = runs[o]
      if r[3] && r[1] == close[1] && (r[1] == '~' ? r[2] == close[2]
          : !((r[4] || close[3]) && (r[5] + close[5]) % 3 == 0 && !(r[5] % 3 == 0 && close[5] % 3 == 0)))
        break
      endif
      o -= 1
    endwhile
    if o < least
      low[key] = k
      if !close[3]
        remove(runs, k)
      else
        k += 1
      endif
      continue
    endif
    var open = runs[o]
    var used = close[1] == '~' ? close[2] : open[2] >= 2 && close[2] >= 2 ? 2 : 1
    add(marks, [open[0], close[0], close[1] == '~' ? 'strike' : used == 2 ? 'bold' : 'italic'])
    if o + 1 < k
      remove(runs, o + 1, k - 1)
    endif
    k = o + 1
    open[2] -= used
    close[2] -= used
    out[open[0]] = strpart(out[open[0]], used)
    out[close[0]] = strpart(out[close[0]], used)
    if open[2] == 0
      remove(runs, o)
      k -= 1
    endif
    if close[2] == 0
      remove(runs, k)
    endif
  endwhile
  if len(runs) > from
    remove(runs, from, -1)
  endif
enddef

# a text as it reads, a line break in it "\n", and its marks [column, length, type]. html: inside
# HTML, where only its tags are marks
def Inline(whole: string, html = false): list<any>
  # (no mark in it, as most lines of prose: as it is, without each mark tried at each place; a long
  # file's preview took seconds, again as typing paused)
  if whole !~ '[`!\[*_<\\~&$:\n]' && whole !~ '\<www\.'
    return [Cap(whole, 60000), []]
  endif
  # (a picture given as data, data:image/png;base64,...: its name is what is shown)
  var text = Cap(whole =~ '[(''"]data:' ? substitute(whole, '[(''"]\zsdata:[^)''"]\{64,}\ze[)''"]', 'data:…', 'g') : whole, 60000)
  var out: list<string> = []
  var marks: list<list<any>> = []
  var runs: list<list<any>> = []
  var opens: list<list<any>> = []
  var tags: list<list<any>> = []
  # (no closing ` of that many further on: not looked for again)
  var never: dict<bool> = {}
  var size = len(text)
  var p = 0
  const next = html ? '[<&\n]' : '[`!\[\]*_<\\~&$:\n]\|\<https\=://\|\<www\.'
  while p < size
    var c = strpart(text, p, 1)
    var m: list<string> = []
    if c == "\n"
      if html || empty(out)
        add(out, ' ')
      else
        # (two blanks before the line's end break it)
        var hard = out[-1] =~ '  $'
        out[-1] = substitute(out[-1], ' \+$', '', '')
        add(out, hard ? "\n" : ' ')
      endif
      p += 1
      continue
    elseif c == '`' && !html
      var ticks = matchstr(text, '^`\+', p)
      var n = len(ticks)
      var end = -1
      if !has_key(never, ticks)
        end = match(text, '`\@1<!' .. ticks .. '`\@!', p + n)
      endif
      if end < 0
        never[ticks] = true
        add(out, ticks)
        p += n
        continue
      endif
      # (`` a`b `` : the blank either side is not part of it)
      var code = substitute(strpart(text, p + n, end - p - n), '\n', ' ', 'g')
      add(out, code =~ '^ .* $' && code =~ '\S' ? strpart(code, 1, len(code) - 2) : code)
      add(marks, [len(out) - 2, len(out), 'code'])
      p = end + n
      continue
    elseif c == '\' && !html
      # (\* is a *: a mark taken as text; one at the line's end breaks it)
      var then = strpart(text, p + 1, 1)
      if then == "\n"
        add(out, "\n")
        p += 2
        continue
      elseif then =~ '[!-/:-@[-`{-~]'
        add(out, then)
        p += 2
        continue
      endif
    elseif c == '$' && !html
      # (a formula: its _ and * are not marks)
      m = matchlist(text, '^\(\$\$\_[^$]\+\$\$\|\$`[^`]\+`\$\|\$\%([^ $`]\|[^ $`][^$`\n]\{-}[^ $`\n\\]\)\$\w\@!\)', p)
      if !empty(m) && stridx(m[1], '](') < 0 && Kind(p > 0 ? matchstr(strpart(text, max([0, p - 8]), min([8, p])), '.$') : '') != 2
        add(out, substitute(m[1], '\n', ' ', 'g'))
        add(marks, [len(out) - 2, len(out), 'code'])
        p += len(m[1])
        continue
      endif
    elseif c == ':' && !html
      m = matchlist(text, '^:\([a-z0-9_+-]\+\):', p)
      if !empty(m) && has_key(emoji, m[1])
        add(out, emoji[m[1]])
        p += len(m[0])
        continue
      endif
    elseif c == '<'
      m = html ? [] : matchlist(text, '^<\(\a[[:alnum:]+.-]\{1,31}:[^ <>\n\t]*\|[[:alnum:].!#$%&''*+/=?^_`{|}~-]\+@[[:alnum:].-]\+\)>', p)
      if !empty(m)
        add(out, m[1])
        add(marks, [len(out) - 2, len(out), 'link'])
        p += len(m[0])
        continue
      endif
      # HTML: a picture's name, a link, bold, italic, struck out and keys as Markdown has them; other
      # tags and comments not shown
      var got = matchstr(text, html ? '^\%(<!--\_.\{-}-->\|<[/?!]\=\a\_[^>]*>\)' : tag, p)
      if got != ''
        p += len(got)
        var name = tolower(matchstr(got, '^</\=\zs\a\w*'))
        if name == 'img'
          add(out, ImgLabel(got))
          add(marks, [len(out) - 2, len(out), 'link'])
        elseif name == 'br'
          add(out, "\n")
          p = matchend(text, '^\s*\n\=\s*', p)
        elseif has_key(kinds, name)
          if got[1] != '/'
            add(tags, [name, len(out)])
            add(out, '')
          else
            var o = len(tags) - 1
            while o >= 0 && tags[o][0] != name
              o -= 1
            endwhile
            if o >= 0
              add(marks, [tags[o][1], len(out), kinds[name]])
              remove(tags, o, -1)
            endif
          endif
        endif
        continue
      endif
    elseif c == '&'
      m = matchlist(text, '^&\(\a\w*\|#\d\{1,7}\|#[xX]\x\{1,6}\);', p)
      if !empty(m) && (m[1][0] == '#' || has_key(entities, m[1]))
        add(out, Char(m[1]))
        p += len(m[0])
        continue
      endif
    elseif c == '[' || c == '!' && strpart(text, p + 1, 1) == '['
      if c == '['
        m = matchlist(text, '^\[^\([^\] \t\n]\+\)\]', p)
        if !empty(m) && has_key(notes, Label(m[1]))
          add(out, '[' .. Note(m[1]) .. ']')
          add(marks, [len(out) - 2, len(out), 'link'])
          p += len(m[0])
          continue
        endif
      endif
      p += c == '!' ? 2 : 1
      add(opens, [len(out), c == '!', true, p, len(runs)])
      add(out, c == '!' ? '![' : '[')
      continue
    elseif c == ']'
      p += 1
      if empty(opens)
        add(out, ']')
        continue
      endif
      var [node, pic, live, from, low] = remove(opens, -1)
      if !live
        add(out, ']')
        continue
      endif
      var to = ''
      m = matchlist(text, tail, p)
      if !empty(m)
        to = m[1]
      else
        # [text][name], [name][] and [name]
        m = matchlist(text, '^\[\(\%([^][\\]\|\\\_.\)*\)\]', p)
        var name = !empty(m) && m[1] =~ '\S' ? m[1] : strpart(text, from, p - 1 - from)
        m = empty(m) ? [''] : m
        to = get(refs, Label(name), '')
        if to == ''
          add(out, ']')
          continue
        endif
      endif
      p += len(m[0])
      Pair(runs, low, out, marks)
      if pic
        var alt = substitute(join(out[node + 1 :], ''), '\n\|▣ ', ' ', 'g')
        alt = trim(alt) != '' ? alt : fnamemodify(substitute(to, '^<\|>$\|[?#].*$', '', 'g'), ':t')
        if node + 1 < len(out)
          remove(out, node + 1, -1)
        endif
        filter(marks, (_, v) => v[0] < node && v[1] <= node)
        out[node] = '▣ ' .. alt
        add(marks, [node - 1, node + 1, 'link'])
      else
        out[node] = ''
        add(marks, [node, len(out), 'link'])
        # (no link in a link)
        for o in opens
          o[2] = o[1] && o[2]
        endfor
      endif
      continue
    elseif c == '*' || c == '_' || c == '~'
      var run = matchstr(text, c == '*' ? '^\*\+' : c == '_' ? '^_\+' : '^[~]\+', p)
      var after = matchstr(text, '^\_.', p + len(run))
      var before = p > 0 ? matchstr(strpart(text, max([0, p - 8]), min([8, p])), '\_.$') : ''
      var [b, a] = [Kind(before), Kind(after)]
      var left = a == 2 || a == 1 && b != 2
      var right = b == 2 || b == 1 && a != 2
      if c != '~' || len(run) <= 2
        add(runs, [len(out), c, len(run), left && (c != '_' || !right || b == 1),
          right && (c != '_' || !left || a == 1), len(run)])
      endif
      add(out, run)
      p += len(run)
      continue
    elseif c == 'h' || c == 'w'
      # (a web address in the text is a link too, as GitHub has it: up to a ) it has no ( for)
      var url = matchstr(text, '^\%(https\=://\|www\.\)[^][ \t\n<>"`]*[^][ \t\n<>"`.,;:!?*_~'']', p)
      while url =~ ')$' && count(url, ')') > count(url, '(')
        url = strpart(url, 0, len(url) - 1)
      endwhile
      if url =~ '\.\|/\w'
        add(out, url)
        add(marks, [len(out) - 2, len(out), 'link'])
        p += len(url)
        continue
      endif
    endif
    # (plain text up to the next possible mark)
    var n = match(text, next, p + 1)
    n = n < 0 ? size : n
    add(out, strpart(text, p, n - p))
    p = n
  endwhile
  Pair(runs, 0, out, marks)
  # where each piece is
  var starts: list<number> = []
  var sum = 0
  for o in out
    add(starts, sum)
    sum += len(o)
  endfor
  add(starts, sum)
  var props: list<any> = []
  for [a, b, type] in marks
    var s0 = starts[a + 1]
    if starts[b] > s0
      add(props, [s0 + 1, starts[b] - s0, 'vimzip_md_' .. type])
    endif
  endfor
  return [join(out, ''), props]
enddef

# a footnote's number: in the order they are referred to
def Note(name: string): number
  var n = notes[Label(name)]
  if n == 0
    n = max(values(notes)) + 1
    notes[Label(name)] = n
  endif
  return n
enddef

# text broken at its "\n"s, each part with its marks
def Parts(text: string, props: list<any>): list<any>
  if stridx(text, "\n") < 0
    return [[text, props]]
  endif
  var res: list<any> = []
  var at = 0
  for part in split(text, "\n", true)
    var some: list<any> = []
    for [col, length, type] in props
      var a = max([col - 1, at])
      var b = min([col - 1 + length, at + len(part)])
      if b > a
        add(some, [a - at + 1, b - a, type])
      endif
    endfor
    add(res, [part, some])
    at += len(part) + 1
  endfor
  return res
enddef

# how many bytes of the text fit the width
def Fits(text: string, width: number): number
  return len(printf('%.' .. width .. 'S', text))
enddef

# the text in lines no wider than that, each with its marks
def Wrap(text: string, marks: list<any>, width: number): list<any>
  var out: list<any> = []
  var start = 0
  var n = len(text)
  # (in the order they start: each line looks at those from the first not ended yet, not all of
  # them, thousands in a long paragraph)
  var props = sort(copy(marks), (a, b) => a[0] - b[0])
  var first = 0
  while start < n
    # (what may fit a line, not all the rest: a long paragraph was copied again for each line)
    var rest = strpart(text, start, 4 * width + 16)
    var end = n
    if start + len(rest) < n || strwidth(rest) > width
      # (a blank just after the width is a place to break too)
      var b = strridx(strpart(rest, 0, Fits(rest, width + 1)), ' ')
      end = start + (b > 0 ? b : max([Fits(rest, width), len(strcharpart(rest, 0, 1))]))
    endif
    var lp: list<any> = []
    while first < len(props) && props[first][0] - 1 + props[first][1] <= start
      first += 1
    endwhile
    var k = first
    while k < len(props) && props[k][0] - 1 < end
      var [col, length, type] = props[k]
      var s0 = max([col - 1, start])
      var e0 = min([col - 1 + length, end])
      if e0 > s0
        add(lp, [s0 - start + 1, e0 - s0, type])
      endif
      k += 1
    endwhile
    add(out, [strpart(text, start, end - start), lp])
    start = end
    while start < n && strpart(text, start, 1) == ' '
      start += 1
    endwhile
  endwhile
  return empty(out) ? [['', []]] : out
enddef

def Untab(s: string): string
  if s !~ '\t'
    return s
  endif
  var out = ''
  for ch in split(s, '\zs')
    out ..= ch == "\t" ? repeat(' ', 4 - strwidth(out) % 4) : ch
  endfor
  return out
enddef

# what is drawn so far: the lines, their marks [line, column, length, type], the line each source
# line is at, and the fenced code [language, first line, last line]
var lines: list<string> = []
var marked: list<any> = []
var map: list<number> = []
var codes: list<any> = []
var total = 80
var Pics: func
# what a line in a list or a quote begins with, and the first one of an item: [text, marks]
var margin: list<any> = ['', []]
var lead: list<any> = []

def Join(a: list<any>, text: string, type: string): list<any>
  return [a[0] .. text, a[1] + (type == '' ? [] : [[len(a[0]) + 1, len(text), type]])]
enddef
def Enter(first: string, rest: string, type: string)
  lead = Join(empty(lead) ? margin : lead, first, type)
  margin = Join(margin, rest, type)
enddef
def Width(): number
  return max([10, total - strwidth(margin[0])])
enddef
# a line drawn, after the margin it is in
def Emit(text: string, marks: list<any> = [], type = '')
  var [pre, pp] = empty(lead) ? margin : lead
  lead = []
  add(lines, text == '' ? substitute(pre, ' \+$', '', '') : pre .. text)
  var l = len(lines)
  for m in pp
    add(marked, [l, m[0], min([m[1], len(lines[-1]) - m[0] + 1]), m[2]])
  endfor
  if stridx(pre, '▎') >= 0
    add(marked, [l, len(pre) + 1, len(text), 'vimzip_md_quote'])
  endif
  if type != ''
    add(marked, [l, len(pre) + 1, len(text), type])
  endif
  for m in marks
    add(marked, [l, len(pre) + m[0], m[1], m[2]])
  endfor
enddef
def Rule(ch: string)
  Emit(repeat(ch, Width()), [], 'vimzip_md_dim')
enddef

def Heading(raw: string, level: number, html = false)
  if !empty(lines) && lines[-1] !~ '^[▎ ]*$' && empty(lead)
    Emit('')
  endif
  var [text, tp] = Inline(trim(raw), html)
  for [part, marks] in Parts(text, tp)
    for [l, lp] in Wrap(part, marks, Width())
      Emit(l, lp, 'vimzip_md_h' .. min([level, 4]))
    endfor
  endfor
  if level <= 2
    Rule(level == 1 ? '━' : '─')
  endif
enddef

# text wrapped to the preview's width
def Text(raw: string, html = false)
  var [text, tp] = Inline(raw, html)
  for [part, marks] in Parts(text, tp)
    for [l, lp] in Wrap(part, marks, Width())
      Emit(l, lp)
    endfor
  endfor
enddef

def Cells(line: string): list<string>
  var s = substitute(substitute(trim(line), '^|', '', ''), '\\\@<!|$', '', '')
  return mapnew(split(s, '\\\@<!|', true), (_, v) => substitute(trim(v), '\\|', '|', 'g'))
enddef

# a table's rows drawn with lines; the line each row starts at
def Table(rows: list<list<string>>, aligns: list<string>, html = false): list<number>
  var width = Width()
  var cols = max(mapnew(rows, (_, v) => len(v)))
  # each cell's parts (<br> breaks one) with their marks
  var cells: list<any> = []
  var widths = repeat([1], cols)
  for r in rows
    var row: list<any> = []
    for c in range(cols)
      var parts: list<any> = []
      var [whole, wp] = Inline(trim(get(r, c, '')), html)
      for [part, marks] in Parts(whole, wp)
        add(parts, [part, marks])
        widths[c] = max([widths[c], strwidth(part)])
      endfor
      add(row, parts)
    endfor
    add(cells, row)
  endfor
  var over = -(width - 3 * cols - 1)
  for w in widths
    over += w
  endfor
  while over > 0
    var big = index(widths, max(widths))
    if widths[big] <= 6
      break
    endif
    widths[big] -= 1
    over -= 1
  endwhile
  var wrapped: list<any> = []
  var tall = false
  var heights: list<number> = []
  for row in cells
    var wr: list<any> = []
    var height = 0
    for c in range(cols)
      var ls: list<any> = []
      for [text, tp] in row[c]
        extend(ls, Wrap(text, tp, widths[c]))
      endfor
      add(wr, ls)
      height = max([height, len(ls)])
    endfor
    # (a line between rows when some take more than one)
    tall = tall || height > 1 && !empty(wrapped)
    add(wrapped, wr)
    add(heights, height)
  endfor
  var Bar = (l: string, m: string, r: string, h: string): string =>
    l .. join(mapnew(widths, (_, w) => repeat(h, w + 2)), m) .. r
  Emit(Bar('┌', '┬', '┐', '─'), [], 'vimzip_md_dim')
  var bar = len('│')
  var starts: list<number> = []
  for r in range(len(wrapped))
    add(starts, len(lines) + 1)
    for k in range(heights[r])
      var line = '│'
      var marks: list<any> = [[1, bar, 'vimzip_md_dim']]
      for c in range(cols)
        var [text, tp] = get(wrapped[r][c], k, ['', []])
        var space = max([0, widths[c] - strwidth(text)])
        var a = get(aligns, c, '')
        var left = a == 'r' ? space : a == 'c' ? space / 2 : 0
        var at = len(line) + 1 + left
        if r == 0 && text != ''
          add(marks, [at + 1, len(text), 'vimzip_md_bold'])
        endif
        for p in tp
          add(marks, [at + p[0], p[1], p[2]])
        endfor
        line ..= ' ' .. repeat(' ', left) .. text .. repeat(' ', space - left) .. ' '
        add(marks, [len(line) + 1, bar, 'vimzip_md_dim'])
        line ..= '│'
      endfor
      Emit(line, marks)
    endfor
    if r == 0 || tall && r < len(wrapped) - 1
      Emit(r == 0 ? Bar('╞', '╪', '╡', '═') : Bar('├', '┼', '┤', '─'), [], 'vimzip_md_dim')
    endif
  endfor
  Emit(Bar('└', '┴', '┘', '─'), [], 'vimzip_md_dim')
  return starts
enddef

def Pad(s: string, width: number): string
  return s .. repeat(' ', width - strwidth(s))
enddef

# a line of a code block, going on in the next where it is longer than the preview is wide
# (one of a minified file: its start)
def CodeLine(whole: string)
  var code = Untab(Cap(whole, 2000))
  var width = Width()
  var room = max([10, width - 2])
  while true
    var k = strwidth(code) > room ? max([1, Fits(code, room)]) : len(code)
    Emit(Pad('  ' .. strpart(code, 0, k), width), [], 'vimzip_md_block')
    code = strpart(code, k)
    if code == ''
      break
    endif
  endwhile
enddef

# pictures alone in a paragraph's text: drawn, side by side while they fit; whether they were
def Drawn(t: string): bool
  if t !~? '!\[\|<img\s'
    return false
  endif
  # (![name][ref] with its address in place)
  var s = substitute(t, '!\[\([^]]*\)\]\%(\[\([^]]*\)\]\|(\@!\)', (m) => {
    var to = get(refs, Label(m[2] =~ '\S' ? m[2] : m[1]), '')
    return to == '' ? m[0] : '![' .. m[1] .. '](' .. to .. ')'
  }, 'g')
  s = substitute(s, '\(!\[[^]]*\]([^)]*)\)\]\[[^]]*\]', '\1](x)', 'g')
  var got = Pics(substitute(s, '\n', ' ', 'g'), len(lines))
  if empty(got)
    return false
  endif
  extend(lines, got[0])
  extend(marked, got[1])
  lead = []
  return true
enddef

const block = 'address\|article\|aside\|base\|basefont\|blockquote\|body\|caption\|center\|col\|colgroup\|dd\|details\|dialog'
  .. '\|dir\|div\|dl\|dt\|fieldset\|figcaption\|figure\|footer\|form\|frame\|frameset\|h[1-6]\|head\|header\|hr\|html\|iframe'
  .. '\|legend\|li\|link\|main\|menu\|menuitem\|nav\|noframes\|ol\|optgroup\|option\|p\|param\|search\|section\|summary\|table'
  .. '\|tbody\|td\|tfoot\|th\|thead\|title\|tr\|track\|ul'
# HTML that begins a block of its own, by its first line: what ends it, 'blank' an empty line
def Html(l: string, para = false): string
  if l !~ '^ \{,3}<[[:alpha:]/!?]'
    return ''
  elseif l =~? '^ *<\%(pre\|script\|style\|textarea\)\%(\s\|>\|$\)'
    return '\c</\%(pre\|script\|style\|textarea\)>'
  elseif l =~ '^ *<!--'
    return '-->'
  elseif l =~ '^ *<?'
    return '?>'
  elseif l =~ '^ *<!\[CDATA\['
    return '\]\]>'
  elseif l =~ '^ *<!\a'
    return '>'
  elseif l =~? '^ *</\=\%(' .. block .. '\)\%(\s\|/\=>\|$\)'
    return 'blank'
  endif
  var got = para ? '' : matchstr(trim(l), tag)
  return got != '' && len(got) == len(trim(l)) ? 'blank' : ''
enddef

# HTML: its text, its headings, lists, tables, pictures and code drawn as Markdown's are
def Tags(whole: string, html = true)
  var text = substitute(whole, '\c<!--\_.\{-}\%(-->\|$\)\|<\(script\|style\|title\)\>\_.\{-}\%(</\1>\|$\)\|<?\_.\{-}\%(?>\|$\)\|<!\[CDATA\[\_.\{-}\%(\]\]>\|$\)\|<!\a[^>]*>\|<\a[^<>]*$', '', 'g')
  if text !~ '\S'
    return
  endif
  const was = [margin, lead]
  var buf = ''
  var level = 0
  var rows: list<list<string>> = []
  var table = 0
  var counts: list<number> = []
  var Flush = () => {
    var t = trim(substitute(buf, '\_s\+', ' ', 'g'))
    buf = ''
    if substitute(t, '\c</\=\%(a\|b\|i\|em\|strong\|span\|font\|picture\|source\|sub\|sup\|small\|code\|kbd\)\>[^>]*>', '', 'g') !~ '\S'
      return
    endif
    if level > 0
      Heading(t, level, true)
    elseif !Drawn(t)
      Text(t, true)
    endif
  }
  var p = 0
  const parts = '\c</\=\%(' .. block .. '\|pre\)\%(\_s[^>]*\)\=/\=>'
  while p < len(text)
    var [got, s0, e0] = matchstrpos(text, parts, p)
    if s0 < 0
      buf ..= strpart(text, p)
      break
    endif
    buf ..= strpart(text, p, s0 - p)
    p = e0
    var name = tolower(matchstr(got, '^</\=\zs\w\+'))
    var ends = got[1] == '/'
    if table > 0
      # (its cells' text in one line, with what breaks it kept)
      if name == 'table'
        table += ends ? -1 : 1
        if table == 0
          filter(rows, (_, r) => !empty(r))
          if !empty(rows)
            Table(rows, [], html)
          endif
          rows = []
        endif
      elseif name == 'tr' && !ends
        add(rows, [])
      elseif name =~ '^t[dh]$' && !ends
        if empty(rows)
          add(rows, [])
        endif
        add(rows[-1], '')
      elseif name =~ '^\%(p\|div\|li\|h[1-6]\|ul\|ol\)$' && ends && !empty(rows) && !empty(rows[-1]) && buf =~ '\S'
        buf ..= '<br>'
      endif
      if !empty(rows) && !empty(rows[-1]) && buf != ''
        var into = name =~ '^t[dhr]$' && !ends ? -1 : 0
        var at = name =~ '^t[dh]$' && !ends ? len(rows[-1]) - 2 : len(rows[-1]) - 1
        var row = rows[-1]
        if name == 'tr' && !ends
          at = -1
        endif
        if at >= 0
          row[at] = substitute(row[at] .. substitute(buf, '\_s\+', ' ', 'g'), name =~ '^t[dhr]$' ? '\%(<br>\s*\)\+$' : '^$', '', '')
        endif
      endif
      buf = ''
      continue
    endif
    Flush()
    if name == 'pre' && !ends
      var end = match(text, '\c</pre>', p)
      end = end < 0 ? len(text) : end
      var code = strpart(text, p, end - p)
      var lang = tolower(matchstr(got .. code, '\c^<pre[^>]*>\_s*\%(<code\)\=\_[^>]\{-}\%(language-\|lang="\)\zs[^" >]\+'))
      Code(split(Plain(substitute(code, '</\=\a\_[^>]*>', '', 'g')), "\n", true), lang, false)
      p = matchend(text, '\c</pre>', end)
      p = p < 0 ? len(text) : p
    elseif name =~ '^h\d$'
      level = ends ? 0 : str2nr(name[1])
    elseif name == 'hr'
      Rule('─')
    elseif name == 'table' && !ends
      table = 1
    elseif name =~ '^[ou]l$'
      if ends && !empty(counts)
        remove(counts, -1)
        [margin, lead] = empty(counts) ? was : [[strpart(margin[0], 0, len(margin[0]) - 2), margin[1]], []]
      elseif !ends
        add(counts, name == 'ol' ? max([1, str2nr(matchstr(got, '\cstart=["'']\=\zs\d\+'))]) : 0)
        if len(counts) > 1
          margin = Join(margin, '  ', '')
        endif
      endif
    elseif name == 'li' && !ends
      var n = get(counts, -1, 0)
      lead = Join(margin, n > 0 ? n .. '. ' : ['• ', '◦ ', '▪ '][max([0, len(counts) - 1]) % 3], '')
      if n > 0
        counts[-1] += 1
      endif
    elseif name == 'summary' && !ends
      # (<summary> of <details>: what opens it)
      buf = '▸ '
    endif
  endwhile
  if table > 0
    for row in rows
      for cell in row
        buf = cell
        Flush()
      endfor
    endfor
  endif
  Flush()
  margin = was[0]
  lead = lead == was[1] ? lead : []
enddef

# a code block on its shade, in the language's colors
def Code(ls: list<string>, lang: string, fenced = true, idx: list<number> = [])
  var code = copy(ls)
  if !fenced
    while len(code) > 1 && code[0] !~ '\S'
      remove(code, 0)
    endwhile
    while len(code) > 1 && code[-1] !~ '\S'
      remove(code, -1)
    endwhile
  else
    var width = Width()
    var text = Pad(repeat(' ', max([0, width - strwidth(lang) - 1])) .. lang, width)
    Emit(text, lang != '' ? [[len(text) - len(lang), len(lang), 'vimzip_md_dim']] : [], 'vimzip_md_block')
  endif
  var first = len(lines) + 1
  for k in range(len(code))
    if k < len(idx)
      At(idx[k])
    endif
    CodeLine(code[k])
  endfor
  add(codes, [lang, first, len(lines)])
enddef

def At(n: number)
  if n >= 0 && map[n] == 0
    map[n] = len(lines) + 1
  endif
enddef

const hr = '^ \{,3}\([-*_]\)\%( *\1\)\{2,} *$'
const item = '^\( \{,3}\)\([-*+]\|\d\{1,9}[.)]\)\( \+\|$\)'
const head = '^ \{,3}#\{1,6}\%( \|$\)'
const fence = '^ \{,3}\zs\%(`\{3,}\%([^`]*$\)\@=\|\~\{3,}\)'
const delims = '^ \{,3}|\= *:\=-\+:\= *\%(| *:\=-\+:\= *\)*|\= *$'

# does this line begin a block of its own, after a paragraph's?
def Stops(l: string): bool
  if l !~ '^ \{,3}[-+*_#>`~<0-9]'
    return l !~ '\S'
  endif
  return l =~ '^ \{,3}>' || l =~ head || l =~ hr || l =~ fence
    || l =~ '^ \{,3}\%([-*+]\|1[.)]\) \+\S' || Html(l, true) != ''
enddef
# is it the last of a paragraph, which goes on in a line without the > or the blanks before it?
def Open(l: string, before: bool): bool
  var t = l
  var n = 0
  while n < 20 && t !~ hr && t =~ '^ \{,3}\%(>\|\%([-*+]\|\d\{1,9}[.)]\) \+\S\)'
    t = substitute(t, '^ \{,3}\%(> \=\|\%([-*+]\|\d\{1,9}[.)]\) \)', '', '')
    n += 1
  endwhile
  return t =~ '\S' && t !~ head && t !~ hr && t !~ fence && (before && n == 0 || t !~ '^ \{4}') && t !~ '^ \{,3}[-*+] *$'
enddef

# how many lines from there on say what a [name] stands for: [name]: address "title"
def Def(ls: list<string>, i: number): number
  if ls[i] !~ '^ \{,3}\['
    return 0
  endif
  var text = ls[i]
  var k = i + 1
  while k < len(ls) && k < i + 8 && ls[k] =~ '\S'
    text ..= "\n" .. ls[k]
    k += 1
  endwhile
  const start = '^ \{,3}\[\%([^][\\]\|\\\_.\)*[^][ \n\\]\%([^][\\]\|\\\_.\)*\]: *\n\= *\%(<[^<>\n]*>\|[^ \n<][^ \n]*\)'
  var got = matchstr(text, start .. '\%( *\n *\| \+\)' .. title .. ' *\%(\n\|$\)\@=')
  got = got != '' ? got : matchstr(text, start .. ' *\%(\n\|$\)\@=')
  return got == '' || got =~ '^ *\[^' ? 0 : count(got, "\n") + 1
enddef
# the names a file has an address or a footnote for (not those in code, nor in a paragraph's midst)
def Learn(ls: list<string>)
  var k = 0
  var para = false
  var ticks = ''
  while k < len(ls)
    var l = ls[k]
    if ticks != '' || l =~ '\%(`\{3}\|\~\{3}\)'
      var t = substitute(l, '^[ >]*\%(\%([-*+]\|\d\+[.)]\) \+\)\=', '', '')
      ticks = ticks == '' ? matchstr(t, fence)
        : t =~ '^[' .. ticks[0] .. ']\{' .. len(ticks) .. ',} *$' ? '' : ticks
      para = false
    elseif l =~ '^[ >]*\%(\%([-*+]\|\d\+[.)]\) \+\)\=\[' && l !~ '^ \{8}'
      var more = [substitute(l, '^[ >]*\%(\%([-*+]\|\d\+[.)]\) \+\)\=', '', '')]
        + mapnew(ls[k + 1 : k + 5], (_, v) => substitute(v, '^[ >]*', '', ''))
      var note = matchstr(more[0], '^\[^\zs[^\] ]\+\ze\]:')
      var n = para || note != '' ? 0 : Def(more, 0)
      if note != ''
        notes[Label(note)] = get(notes, Label(note), 0)
      elseif n > 0
        var m = matchlist(join(more, "\n"), '^\[\(\%([^][\\]\|\\\_.\)*\)\]:\_s*\(<[^>\n]*>\|[^ \n]\+\)')
        if !empty(m) && !has_key(refs, Label(m[1]))
          refs[Label(m[1])] = m[2]
        endif
        k += n - 1
      else
        para = true
      endif
    else
      para = l =~ '[^ >]' && l !~ head && l !~ hr && l !~ '^ *<'
    endif
    k += 1
  endwhile
enddef

# the lines of a file, a quote or a list item drawn; idx: the source line each one is
def Blocks(ls: list<string>, idx: list<number>, depth: number, bullets: number)
  var i = 0
  var n = len(ls)
  # (the list the last item was in: its mark and number)
  var kind = ''
  var number = 0
  while i < n
    var t = ls[i]
    At(idx[i])
    if t !~ '\S'
      if empty(lead)
        Emit('')
      endif
      i += 1
      continue
    endif
    var m = t =~ hr ? [] : matchlist(t, item)
    if empty(m)
      kind = ''
    endif
    if t =~ '^ \{4}'
      # a code block indented by four
      var code: list<string> = []
      var to = i
      while to < n && (ls[to] =~ '^ \{4}' || ls[to] !~ '\S')
        add(code, strpart(ls[to], 4))
        to += 1
      endwhile
      while code[-1] !~ '\S'
        remove(code, -1)
      endwhile
      for k in range(len(code))
        At(idx[i + k])
        CodeLine(code[k])
      endfor
      i += len(code)
      continue
    endif
    var close = Html(t)
    if close != ''
      var from = i
      while i < n && (close == 'blank' ? ls[i] =~ '\S' : i == from || ls[i - 1] !~ close)
        At(idx[i])
        i += 1
      endwhile
      # (a <table> with empty lines in it: to its end)
      if close == 'blank' && t =~? '^ *<table\>'
        var all = join(ls[from : i - 1], "\n")
        var end = match(ls, '\c</table>', i)
        if all !~? '</table>' && end > 0 && end - i < 3000
          i = end + 1
          Tags(join(ls[from : end], "\n"), false)
          continue
        endif
      endif
      Tags(join(ls[from : i - 1], "\n"))
      continue
    endif
    # fenced code: in its language's colors on a shaded block across the preview
    var ticks = matchstr(t, fence)
    if ticks != ''
      var ind = '^ \{,' .. stridx(t, ticks) .. '}'
      var lang = tolower(matchstr(trim(strpart(t, stridx(t, ticks) + len(ticks))), '^{\=\.\=\zs[^ {},]*'))
      # (in [ ]: a ~ alone is the last :s text to vim, E33, or a block of ~~~ that never closed)
      var ends = '^ \{,3}[' .. ticks[0] .. ']\{' .. len(ticks) .. ',} *$'
      var to = match(ls, ends, i + 1)
      to = to < 0 ? n : to
      Code(to > i + 1 ? mapnew(ls[i + 1 : to - 1], (_, v) => substitute(v, ind, '', '')) : [], lang, true,
        to > i + 1 ? idx[i + 1 : to - 1] : [])
      if to < n
        At(idx[to])
      endif
      Emit(repeat(' ', Width()), [], 'vimzip_md_block')
      i = to + 1
      continue
    endif
    if t =~ '^ \{,3}\$\$ *$'
      # a formula over some lines: as it is, its _ and * no marks
      var to = match(ls, '\$\$ *$', i + 1)
      if to > 0
        for k in range(i, to)
          At(idx[k])
          CodeLine(ls[k])
        endfor
        i = to + 1
        continue
      endif
    endif
    if t =~ head
      # (closing #s only after a blank: # C# keeps its #)
      Heading(substitute(substitute(t, '^ *#\+ *', '', ''), '\%(^\| \+\)#\+ *$', '', ''), len(matchstr(t, '#\+')))
      i += 1
      continue
    endif
    if t =~ hr
      Rule('─')
      i += 1
      continue
    endif
    if t =~ '^ \{,3}>' && depth < 20
      i = Quote(ls, idx, i, depth, bullets)
      continue
    endif
    if !empty(m) && depth < 20
      # a list's item: its lines are those as far in as its text
      var mark = m[2]
      var step = len(m[1]) + len(mark) + (m[3] == '' || len(m[3]) > 4 || t =~ '^ *\S\+ *$' ? 1 : len(m[3]))
      var type = mark[-1]
      number = type != kind ? str2nr(mark) : number + 1
      kind = type
      var body = [strpart(t, step)]
      var at = [idx[i]]
      var fenced = matchstr(body[0], fence)
      var open = fenced == '' && Open(body[0], false)
      var empty_ = body[0] !~ '\S'
      i += 1
      while i < n
        var l = ls[i]
        if l !~ '\S'
          if empty_ && len(body) == 1
            break
          endif
          open = false
          add(body, '')
        elseif l =~ '^ \{' .. step .. '}'
          l = strpart(l, step)
          if fenced != ''
            fenced = l =~ '^ \{,3}[' .. fenced[0] .. ']\{' .. len(fenced) .. ',} *$' ? '' : fenced
            open = false
          else
            fenced = matchstr(l, fence)
            open = fenced == '' && Open(l, open)
          endif
          add(body, l)
        elseif open && !Stops(l) && l !~ item
          add(body, l =~ '^ *=\+ *$' ? '\' .. trim(l) : '    ' .. trim(l, ' ', 1))
        else
          break
        endif
        add(at, idx[i])
        i += 1
      endwhile
      while len(body) > 1 && body[-1] !~ '\S'
        remove(body, -1)
        remove(at, -1)
        i -= 1
      endwhile
      var box = matchlist(body[0], '^ *\[\([ xX]\)\] \+\S')
      var sign = type =~ '[-*+]' ? ['• ', '◦ ', '▪ '][bullets % 3] : number .. '. '
      if !empty(box)
        body[0] = substitute(body[0], '^ *\[.\] \+', '', '')
        sign = (type =~ '[-*+]' ? '' : sign) .. (box[1] == ' ' ? '☐ ' : '☑ ')
      endif
      var was = margin
      Enter(sign, repeat(' ', strwidth(sign)), '')
      Blocks(body, at, depth + 1, bullets + (type =~ '[-*+]' ? 1 : 0))
      if !empty(lead)
        Emit('')
      endif
      margin = was
      continue
    endif
    var def = Def(ls, i)
    if def > 0
      for k in range(i, i + def - 1)
        At(idx[k])
      endfor
      i += def
      continue
    endif
    # a table: columns lined up, drawn with lines
    if IsTable(ls, i)
      var aligns = mapnew(Cells(ls[i + 1]), (_, v) => v =~ '^:.*:$' ? 'c' : v =~ ':$' ? 'r' : '')
      var rows = [Cells(t)]
      var j = i + 2
      while j < n && !Stops(ls[j])
        # (no more of them than its head has)
        add(rows, Cells(ls[j])[: len(rows[0]) - 1])
        j += 1
      endwhile
      var starts = Table(rows, aligns)
      map[idx[i]] = starts[0]
      map[idx[i + 1]] = starts[0]
      for k in range(1, len(rows) - 1)
        map[idx[i + 1 + k]] = starts[k]
      endfor
      i = j
      continue
    endif
    # a paragraph: the lines after joined into one (a line break in the file is a space in Markdown;
    # two spaces, \ or <br> at its end break it), then wrapped to the preview's width
    var note = matchlist(t, '^ \{,3}\[^\([^\] ]\+\)\]: *\(.*\)$')
    if !empty(note)
      t = note[2]
      var sign = '[' .. Note(note[1]) .. '] '
      Enter(sign, '', '')
    endif
    # (the lines in a list, joined once: a paragraph of 20000 lines was copied whole for each, and
    # its end searched each time, a minute)
    var parts = [trim(t, ' ', 1)]
    var level = 0
    i += 1
    while i < n
      var c = ls[i]
      # (a heading underlined, Title / =====, or with ----- under it: not a rule there)
      if c =~ '^ \{,3}\%(=\+\|-\+\) *$'
        level = c =~ '=' ? 1 : 2
        At(idx[i])
        i += 1
        break
      elseif Stops(c) || IsTable(ls, i)
        break
      elseif len(parts) == 1 && t =~ '^ *<\=!\=\[' && !empty(note) && c =~ '^ \{,3}\[^'
        break
      elseif c =~ '^ \{,3}\[^[^\] ]\+\]:'
        break
      endif
      add(parts, trim(c, ' ', 1))
      At(idx[i])
      i += 1
    endwhile
    if level > 0
      Heading(join(parts, "\n"), level)
      continue
    endif
    # (lines of pictures alone at its start: drawn)
    var pics = 0
    while pics < len(parts) && parts[pics] =~? '^\[*!\[\|^<\%(img\|a\|picture\|source\|/\)'
      pics += 1
    endwhile
    if pics > 0 && Drawn(join(parts[: pics - 1], ' '))
      parts = parts[pics :]
    endif
    if !empty(parts)
      Text(trim(join(parts, "\n"), ' ', 2))
    endif
  endwhile
enddef

def IsTable(ls: list<string>, i: number): bool
  return i + 1 < len(ls) && ls[i + 1] =~ '[|:]' && ls[i + 1] =~ delims && ls[i] =~ '|\|^ *\S' && ls[i] !~ '^ \{4}'
    && len(Cells(ls[i])) == len(Cells(ls[i + 1]))
enddef

# a quote from there on; the line after it
def Quote(ls: list<string>, idx: list<number>, from: number, depth: number, bullets: number): number
  var body: list<string> = []
  var at: list<number> = []
  var i = from
  var open = false
  var fenced = ''
  while i < len(ls)
    var l = ls[i]
    if l =~ '^ \{,3}>'
      l = substitute(l, '^ *> \=', '', '')
      if fenced != ''
        fenced = l =~ '^ \{,3}[' .. fenced[0] .. ']\{' .. len(fenced) .. ',} *$' ? '' : fenced
        open = false
      else
        fenced = matchstr(l, fence)
        open = fenced == '' && Open(l, open)
      endif
      add(body, l)
    elseif open && !Stops(l) && l !~ item
      add(body, l =~ '^ *=\+ *$' ? '\' .. trim(l) : '    ' .. trim(l, ' ', 1))
    else
      break
    endif
    add(at, idx[i])
    i += 1
  endwhile
  # (GitHub's notes: > [!NOTE], [!TIP], [!IMPORTANT], [!WARNING], [!CAUTION])
  var note = matchlist(body[0], '\c^ *\[!\(note\|tip\|important\|warning\|caution\)\] *\(.*\)$')
  var type = empty(note) ? 'vimzip_md_dim' : 'vimzip_md_' .. tolower(note[1])
  var was = margin
  Enter('▎ ', '▎ ', type)
  if !empty(note)
    Emit({note: 'ⓘ Note', tip: '✓ Tip', important: '❢ Important', warning: '△ Warning',
      caution: '⊘ Caution'}[tolower(note[1])], [], type)
    if note[2] =~ '\S'
      body[0] = note[2]
    else
      remove(body, 0)
      remove(at, 0)
    endif
  endif
  Blocks(body, at, depth + 1, bullets)
  if !empty(lead)
    Emit('')
  endif
  margin = was
  return i
enddef

# a line's tabs before its text as the blanks they reach to
def Margins(l: string): string
  if stridx(l, "\t") < 0
    return l
  endif
  var pre = matchstr(l, '^\%([ \t>]\|\%([-*+]\|\d\{1,9}[.)]\|#\{1,6}\)[ \t]\)*')
  return Untab(pre) .. strpart(l, len(pre))
enddef

# [lines, marks [line, column, length, type], the line each source line is at, fenced code [language,
# first line, last line]]. Pictures(line, lines so far): a line of pictures alone drawn, its [lines,
# marks], or [] for text. elsewhere: lines of the file elsewhere that say what a [name] stands for
export def Render(src: list<string>, width: number, Pictures: func, elsewhere: list<string> = []): list<any>
  [lines, marked, codes, margin, lead, refs, notes] = [[], [], [], ['', []], [], {}, {}]
  total = width
  Pics = Pictures
  map = repeat([0], len(src))
  var i = 0
  var n = len(src)
  # (the settings a site's pages begin with, --- to ---: not shown, as in VSCode; they were a paragraph)
  if n > 2 && src[0] =~ '^---\s*$' && src[1] =~ '^\%(#\|[[:alnum:]_][^:]*:\%(\s\|$\)\)'
    var end = match(src, '^\%(---\|\.\.\.\)\s*$', 1)
    if end > 0
      i = end + 1
      while i < n && src[i] !~ '\S'
        i += 1
      endwhile
      map = repeat([1], i) + repeat([0], n - i)
    endif
  endif
  var ls = mapnew(src[i :], (_, l) => Margins(l))
  Learn(ls)
  Learn(elsewhere)
  Blocks(ls, range(i, n - 1), 0, 0)
  if empty(lines)
    lines = ['']
  endif
  var last = 1
  for k in range(n)
    last = map[k] == 0 ? last : min([map[k], len(lines)])
    map[k] = last
  endfor
  return [lines, marked, map, codes]
enddef
