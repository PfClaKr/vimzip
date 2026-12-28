" <!-- comments --> in the markup
syn region svelteComment start="<!--" end="-->" contains=@Spell
hi def link svelteComment Comment
for s:lang in ['scss', 'sass', 'less', 'stylus']
  if search('<style\>[^>]*\<lang=["'']' . s:lang, 'nw')
    unlet! b:current_syntax
    execute 'syn include @vzStyle_' . s:lang . ' syntax/' . s:lang . '.vim'
    execute 'syn region vzStyle start=+<style\>[^>]*\<lang=["'']' . s:lang . '["''][^>]*>+ end=+</style>+me=s-1 keepend contains=htmlTag,@vzStyle_' . s:lang
  endif
endfor
let b:current_syntax = &syntax
