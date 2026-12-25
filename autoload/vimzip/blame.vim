vim9script
# Space gB: each commit's hash in a color of its own, as fugitive has it (see s:BlameColors in vimrc).
# Its own went over every line with four substitutes, twice, as the window opened: 0.4 s for a 6000
# line file. Here each commit once.
var colors: dict<string> = {}

export def Highlight()
  for [hash, cterm] in items(colors)
    if cterm != '' || has('gui_running') || &termguicolors
      execute 'highlight FugitiveblameHash' .. hash .. ' guifg=#' .. hash .. cterm
    else
      execute 'highlight link FugitiveblameHash' .. hash .. ' Identifier'
    endif
  endfor
enddef

export def Colors()
  for x in split('0123456789abcdef', '\zs')
    execute 'syntax match FugitiveblameHashGroup' .. x .. ' "\%(^\^\=[*?]*\)\@<=' .. x .. '\x\{5,\}\>" nextgroup=FugitiveblameAnnotation,FugitiveblameOriginalLineNumber,fugitiveblameOriginalFile skipwhite'
  endfor
  var seen: dict<bool> = {'000000': true}
  var done: dict<bool> = {}
  for l in getline(1, '$')
    var orig = matchstr(l, '^\^\=[*?]*\zs\x\{6\}')
    if orig == '' || has_key(seen, orig)
      continue
    endif
    seen[orig] = true
    var [r, g, b] = [str2nr(orig[0], 16), str2nr(orig[2], 16), str2nr(orig[4], 16)]
    # (readable on the dark background: not darker than #202020)
    var hash = ''
    for d in [r, g, b]
      hash ..= printf('%02x', (d * 16 + 15 - d) * 3 / 4 + 32)
    endfor
    if has_key(done, hash)
      continue
    endif
    done[hash] = true
    if str2nr(&t_Co) == 256
      var color = 16 + (r + 1) / 3 * 36 + (g + 1) / 3 * 6 + (b + 1) / 3
      colors[hash] = ' ctermfg=' .. (color == 16 ? 235 : color == 231 ? 255 : color)
    else
      colors[hash] = ''
    endif
    execute 'syntax match FugitiveblameHash' .. hash .. ' "\%(^\^\=[*?]*\)\@<=' .. orig[0] .. '\x' .. orig[2] .. '\x' .. orig[4] .. '\x*" contained containedin=FugitiveblameHashGroup' .. orig[0]
  endfor
  syntax match FugitiveblameUncommitted "\%(^\^\=[?*]*\)\@<=\<0\{7,\}\>" nextgroup=FugitiveblameAnnotation,FugitiveblameScoreDebug,FugitiveblameOriginalLineNumber,FugitiveblameOriginalFile skipwhite
  Highlight()
enddef
