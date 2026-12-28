vim9script
# Files vim does not know by their name, or takes for something else: the endings and names each language has
# (as GitHub's list of languages gives them), and what tells apart those that share an ending.

# by ending: only those vim gives no type for
const Endings: dict<string> = {
  augeas: 'aug',
  actionscript: 'as3', agda: 'agda lagda', aiken: 'ak', ampl: 'ampl', apache: 'apacheconf vhost', apexcode: 'apex', aspvbs: 'asa',
  asm: 'a51 nas x68', autohotkey: 'ah1 ah2 ahkl', awk: 'auk mawk nawk', ballerina: 'bal', bib: 'bibtex', bindzone: 'arpa',
  blade: 'blade', c: 'cats idc upc nc xc rsh', caddyfile: 'caddyfile', cf: 'cfml', chapel: 'chpl', circom: 'circom', clarity: 'clar', clojure: 'boot cl2 cljscm hic',
  cobol: 'cobol ccp', coffee: '_coffee cjsx iced cson litcoffee em emberscript', conf: 'hxml ', coq: 'coq', cpp: 'mq4 mq5 mqh hc cp', cs: 'ashx asmx linq', csound: 'orc udo csd sco',
  cypher: 'cyp', d2: 'd2', dircolors: 'dircolors', dosini: 'container dof lektorproject prefs cylc', dylan: 'dyl',
  editorconfig: 'editorconfig', ejs: 'ect jst', erlang: 'app yrl', eruby: 'ecr deface', esdl: 'edgeql', factor: 'factor-rc',
  flatbuffers: 'fbs', forth: 'forth ', fortran: 'fppi', freemarker: 'ftlh', fstar: 'fst fsti', futhark: 'fut',
  gap: 'gap', gcode: 'gcode gco cnc nc1 tap ngc', gdb: 'gdbinit', gdresource: 'gdnlib gdns', gdshader: 'gdshaderinc', gitconfig: 'gitconfig',
  gitignore: 'gitignore', glsl: 'fp frg fshader geo glslf glslv gshader vrx vshader', gnuplot: 'gnu plot plt', groovy: 'grt gtpl nf',
  gtkrc: 'gtkrc', haml: 'haml.deface', handlebars: 'handlebars', haxe: 'hxsl', hcl: 'workflow', hlsl: 'cginc fx fxh hlsli usf ush compute',
  hocon: 'hocon', html: 'hta html.hl mjml', icalendar: 'ical', imba: 'imba', ink: 'ink', isabelle: 'thy', iss: 'isl', java: 'aj ',
  javascript: '_js bones jsfl jslib jspre jss njs sjs ssjs xsjs xsjslib snap djs', jcl: 'jcl', jsonc: 'sublime-build sublime-color-scheme sublime-commands sublime-completions sublime-keymap'
    .. ' sublime-macro sublime-menu sublime-mousemap sublime-theme sublime_metrics sublime_session',
  json: '4DForm 4DProject JSON-tmLanguage slnlaunch yyp maxpat maxhelp maxproj', jsp: 'tag', kusto: 'csl kql', lean: 'hlean', lisp: 'eld emacs ny podsl lfe wisp',
  livescript: 'ls _ls', logos: 'xm xi', logtalk: 'logtalk', lookml: 'lkml lookml', lsl: 'lslp', lua: 'p8 pd_lua rbxs wlua', make: 'mkfile', mako: 'mako mao',
  maple: 'maple', markdown: 'mkdown workbook ronn', matlab: 'mumps', maxscript: 'mcr', mediawiki: 'mediawiki wikitext', minizinc: 'mzn dzn', mma: 'mathematica ma nbp wls wlt',
  mmix: 'mmk', moonbit: 'mbt mbti', netlogo: 'nlogo', nginx: 'nginxconf', nim: 'nimrod', objc: 'sj', objdump: 'c-objdump c++-objdump c++objdump cpp-objdump cxx-objdump d-objdump',
  ocaml: 'mligo eliom eliomi ml4', opencl: 'opencl', openqasm: 'qasm', overpassql: 'overpassql', oz: 'oz', p4: 'p4', pascal: 'pascal dfm lfm fmx', pddl: 'pddl', pegjs: 'pegjs peggy',
  perl: 'perl ph', php: 'phps aw', pig: 'pig', plantuml: 'puml iuml plantuml pu wsd', plsql: 'bdy pck plb spc tpb tps vw', prolog: 'prolog yap', purebasic: 'pb pbi',
  python: 'numpy numpyw numsc lmi py3 pyde pyp pyt rpy tac vpy xpy xsh sagews', qsharp: 'qs', r: 'rhistory rsx', racket: 'scrbl', ragel: 'rl', raku: '6pl 6pm nqp p6l p6m pl6', reason: 'religo re rei',
  rebol: 'reb r2 r3 rebol red', redscript: 'reds', rexx: 'pprx', rhai: 'rhai', ring: 'ring', rpgle: 'sqlrpgle', rst: 'rest rdoc', ruby: 'mirah duby druby eye god mspec pluginspec prawn rbuild rbx ruby watchr',
  scala: 'kojo', scheme: 'sps', sh: 'command pacscript sbatch slurm ', slim: 'slim', sml: 'fun ', smt2: 'smt2 z3', snakemake: 'snakefile', sourcepawn: 'sma pwn', spice: 'cir ckt',
  sql: 'db2 udf viw ', sqf: 'sqf hqf', stan: 'stan', stata: 'doh matah sthlp', stp: 'step', surql: 'surql', systemverilog: 'tlv', tact: 'tact', tcl: 'adp', template: 'gohtml tftpl', terraform: 'tofu', tex: 'lbx',
  textile: 'textile', tmux: 'tmux', toit: 'toit', typescript: 'ets', vala: 'vapi', vb: 'vbhtml Dsr ctl', vcl: 'vcl', vdf: 'vmf', velocity: 'vtl vm', verilog: 'veo', veryl: 'veryl',
  vhdl: 'vhf vhi vhs vht vhw', vim: 'vim9 vmb', webidl: 'webidl', webvtt: 'vtt', wgsl: 'wesl', wren: 'wren',
  xml: 'adml admx ant axaml builds ccproj ccxml clixml cproject cscfg csdef ct depproj dita ditamap ditaval dotsettings eclxml fxml glade gmx gpx grxml iml ivy jelly jsproj kml kid meta4 mxml natvis ndproj nproj'
    .. ' odd osm pkgproj proj pubxml qhelp rbxmx rdf scxml sfproj shproj srdf storyboard sublime-snippet tml ux vsixmanifest vssettings vstemplate vxml wixproj wsb wxi wxl x3d xacro xib xmp xproj xspec'
    .. ' zcml dae plist owl stTheme tmCommand tmLanguage tmPreferences tmSnippet tmTheme xpl xproc lvproj lvclass lvlib mtml xsp-config',
  xtend: 'xtend', yacc: 'yacc bison jison', lex: 'flex jflex jisonlex', yaml: 'mir reek rviz sublime-syntax yaml-tmlanguage cwl prefab asset unity anim controller meta ', yul: 'yul', zeek: 'zeek bro', zephir: 'zep', clipper: 'prw',
  aspx: 'aspx ascx asax master', bsl: 'bsl', apl: 'apl dyalog', alloy: 'als', avisynth: 'avs avsi', blitzmax: 'bmx', boo: 'boo', boogie: 'bpl', carbon: 'carbon', cds: 'cds',
  ceylon: 'ceylon', clarion: 'clw', dm: 'dm', dataweave: 'dwl', flux: 'flux', golo: 'golo', igor: 'ipf', imagej: 'ijm', io: 'io', jai: 'jai', jolie: 'ol iol', jte: 'jte',
  lasso: 'lasso las lasso8 lasso9', lobster: 'lobster', lolcode: 'lol', macaulay2: 'm2', mcfunction: 'mcfunction', mint: 'mint', monkey: 'monkey monkey2', nasl: 'nasl',
  nearley: 'ne nearley', nit: 'nit', ooc: 'ooc', papyrus: 'psc', powerbuilder: 'sra sru srw srd srm', praat: 'praat', propellerspin: 'spin', pact: 'pact', turing: 'tu', urweb: 'ur urs',
  whiley: 'whiley', x10: 'x10', xojo: 'xojo_code xojo_menu xojo_script xojo_toolbar xojo_window rbbas rbfrm', mrc: 'mrc', cocci: 'cocci', skript: 'sk', selinux: 'te', ebnf: 'ebnf',
  lark: 'lark', talon: 'talon', inform7: 'ni i7x', edge: 'edge', avdl: 'avdl', pir: 'pir pasm', fea: 'fea', livecode: 'livecodescript', zil: 'zil zap mud',
  dockerfile: 'docker', cucumber: 'story', mail: 'mbox', c3: 'c3i c3t', sieve: 'siv',
}
# by name
const Names: dict<string> = {
  apache: 'apache2.conf', caddyfile: 'Caddyfile', coffee: 'Slakefile', conf: '_curlrc .ackrc ackrc .perltidyrc .yardopts mocha.opts .ert-runner torrc _redirects .browserslistrc browserslist .astylerc .tm_properties'
    .. ' .shellcheckrc kakrc hosts HOSTS',
  clojure: 'riemann.config', dircolors: 'DIR_COLORS _dir_colors _dircolors dir_colors', dosini: '.codespellrc .gitreview .perlcriticrc vlcrc .hgrc hgrc .pdbrc .bumpversion.cfg .mypy.ini',
  erlang: 'rebar.config.lock rebar.lock', factor: '.factor-boot-rc .factor-rc', gitcommit: '.gitmessage', gitconfig: '.tgitconfig config.worktree',
  gitignore: '.agignore .aiexclude .aiignore .atomignore .babelignore .bzrignore .ckignore .clang-format-ignore .coffeelintignore .cursorignore .cvsignore .easignore .eleventyignore .elpaignore .eslint-ignore'
    .. ' .markdownlintignore .nodemonignore .nxignore .stow-local-ignore gitignore-global gitignore_global .geminiignore .railwayignore .funcignore .ebignore .artifactignore .trivyignore .gitleaksignore .semgrepignore .solhintignore .spectralignore',
  groovy: 'nextflow.config', haproxy: 'haproxy.cfg', json: '.auto-changelog .autorc .htmlhintrc .imgbotconfig .releaserc .secrets.baseline .tern-config .tern-project MODULE.bazel.lock mcmod.info .markdownlintrc .commitlintrc'
    .. ' .mocharc .parcelrc .proxyrc .sequelizerc .graphqlrc .stylelintrc .babelrc.json .npmpackagejsonlintrc .czrc .cz.json .textlintrc .lighthouserc .postcssrc .remarkrc .spectral',
  ld: 'ld.script', lisp: '.abbrev_defs .gnus .spacemacs .viper Cask Eask Project.ede _emacs abbrev_defs', make: 'mkfile Makefile.common', markdown: 'contents.lr', nanorc: 'nanorc', nu: 'Nukefile',
  perl: 'Rexfile ack cpanfile cpanfile.snapshot', php: '.php_cs .php_cs.dist Phakefile', procfile: 'Procfile Procfile.dev', puppet: 'Modulefile', python: '.gclient DEPS .pythonrc .pythonstartup',
  r: '.Rapp.history expr-dist', ruby: '.simplecov Appraisals Buildfile Jarfile Mavenfile Snapfile Steepfile Thorfile buildfile Pluginfile Scanfile Gymfile Screengrabfile .irb_history Cheffile Berksfile.lock Vagrantfile.local',
  sh: '.bash_functions .flaskenv bash_aliases bash_logout bash_profile kshrc profile xinitrc xsession .xsessionrc .xserverrc 9fs', csh: 'cshrc', zsh: 'zprofile', sshconfig: 'ssh-config sshconfig sshconfig.snip', sshdconfig: 'sshd-config',
  tcl: 'owh starfield', toml: 'mise.local.lock mise.lock pdm.lock', xcompose: 'XCompose xcompose', yaml: 'glide.lock', xml: '.classpath .cproject .project Settings.StyleCop',
  jproperties: 'MANIFEST.MF', gdb: 'gdbinit',
  dockerfile: 'Singularity',
}
# by what one of its first lines looks like, where vim takes the ending for one language only
const Shader = '^\s*#\s*version\s\+\d\|^\s*\%(\%(in\|out\|uniform\|varying\|attribute\)\s\+\%([a-z]\+p\s\+\)\=\%([biu]\=vec\|mat\|float\|sampler\|int\)\|precision\s\+[a-z]\+p\s\)\|\<gl_\%(Position\|Frag\)'
const Forth = '^:\s\+\S\+\s\+\%(\S\+\s\+\)*;\|^\\ \|^( .*)\s*$'
const Within: dict<list<list<string>>> = {
  as: [['^\s*\%(package\>.*{\=\s*$\|import\s\+[[:alnum:]_.]\+[*]\=;\)\|\<\%(function\|var\)\s\+\h\w*\s*[(:]', 'actionscript'], ['^\s*\%(#include\|class\|void\|int\|bool\|float\|enum\|namespace\|\/\/\|shared\|funcdef\)\>', 'cpp']],
  cls: [['\c^\s*\%(@\h\w*\s*\)*\%(global\|public\|private\|virtual\|abstract\)\s\+.*\<\%(class\|interface\|enum\)\>', 'apexcode']],
  trigger: [['\c^\s*trigger\s\+\h\w*\s\+on\s', 'apexcode'], ['.', 'sql']],
  mo: [['^\s*\%(within\|model\|package\|block\|partial\s\+\h\w*\|connector\|record\)\>', 'modelica'], ['^\s*\%(import\|actor\|module\|persistent\|shared\|type\|let\|\/\/\)\>\=', 'motoko']],
  fs: [[Shader, 'glsl'], [Forth, 'forth']], vs: [[Shader, 'glsl']], gs: [[Shader, 'glsl']], fsh: [[Shader, 'glsl']], vsh: [[Shader, 'glsl']],
  f: [[Forth, 'forth']], for: [[Forth, 'forth']],
  shader: [['^\s*Shader\s*"', 'shaderlab'], [Shader, 'glsl']],
  ttl: [['\c^\s*@\=\%(prefix\|base\)\s\|^\s*<[a-z]\+:[^>]*>\s', 'turtle']],
  d: [['^[^[:blank:]#:]\+\.\%(o\|obj\|lo\|a\|js\|rlib\|rmeta\):\%(\s\|$\)', 'make']],
  i: [['^# \d\+ "', 'c'], ['^%\%(module\|{\)', 'swig']],
  tpl: [['{{-\=\s*\%(define\|if\|with\|range\|include\|\/\*\|\.\)', 'template']],
  conf: [['^\s*\%(server_name\|listen\|proxy_pass\|worker_connections\|upstream\s\+\S\+\s*{\|location\s\+[~^=/@]\)', 'nginx'], ['^\s*<\%(VirtualHost\|Directory\|IfModule\|Location\|Files\|Proxy\)\>', 'apache'], ['^\[\%(Unit\|Service\|Socket\|Install\|Match\|Network\|Journal\|Resolve\|Manager\)\]', 'systemd']],
  x: [['^\s*%\%(hook\|ctor\|group\|new\|orig\|end\|subclass\|config\)\>', 'logos'], ['^\s*\%(SECTIONS\|MEMORY\|OUTPUT_FORMAT\|OUTPUT_ARCH\|ENTRY\)\>', 'ld']],
  asc: [['^-----BEGIN PGP', 'text'], ['^=\+ \S\|^:\h[[:alnum:]-]*:', 'asciidoc']],
  pro: [['^\s*-\%(keep\|dontwarn\|dontobfuscate\|assumenosideeffects\|optimization\|if\s\+class\)', 'conf']],
  t: [['^\s*use\s\+v6\>', 'raku']],
  sc: [['\<SynthDef\>\|\.play\>\|^\s*(\s*$\|\<SinOsc\>\|^\h\w*\s*:\s*\h\w*\s*{', 'supercollider']],
  mod: [['^module\s\+[^[:blank:];]\+\s*$', 'gomod'], ['^\s*\%(DEFINITION\s\+\|IMPLEMENTATION\s\+\)\=MODULE\s\+\h', 'modula2'], ['^\s*\%(set\|param\|var\|maximize\|minimize\|subject to\|s\.t\.\)\s\+[^=]*[;:]', 'ampl']],
  inc: [['^\s*\%(section\|segment\|global\|extern\|%macro\|%define\|%include\|bits\)\s', 'nasm'], ['^\s*\%(ifeq\|ifneq\|ifdef\|ifndef\|include\|define\)\s\+[^;"]*$\|^[A-Z_]\+\s*[:+?]\==\s*[^"]*$\|^\.PHONY', 'make']],
  ms: [['\c^\s*\%(macroscript\|rollout\|utility\|plugin\|fn\s\)', 'maxscript']],
  yy: [['^\s*{\s*$\|^\s*{"', 'json']],
  bb: [['^#!.*\<bb\>\|^\s*(\%(ns\|require\|def\|defn\)\s', 'clojure']],
  ks: [['^%\%(packages\|post\|pre\|include\|addon\|end\)\>\|^\%(rootpw\|bootloader\|clearpart\|autopart\)\>', 'kickstart'], ['^\s*\%(import\s\+[a-z][[:alnum:]_.]*$\|package\s\+[a-z][[:alnum:]_.]*$\|val\s\|fun\s\)', 'kotlin']],
  sp: [['^\s*#\%(include\s*<\|pragma\s\+\)\|^\s*\%(public\|stock\)\s', 'sourcepawn']],
  mat: [['^%YAML\|^%TAG', 'yaml']], pkg: [['^\s*{', 'json']],
  ll: [['^\s*\%(define\|declare\|target\s\+\%(triple\|datalayout\)\|source_filename\|@[-[:alnum:]_.$"]\+\s*=\|%[-[:alnum:]_.$"]\+\s*=\|!\d\+\s*=\)\|^; ModuleID', 'llvm']],
  cs: [['^\S\+ subclass: #', 'st']],
  st: [['\c^\s*\%(\%(PROGRAM\|FUNCTION_BLOCK\|FUNCTION\|TYPE\)\s\+\h\|VAR\%(_\w\+\)\=\s*$\)', 'iecst']],
  ftl: [['<\/\=[#@][[:alpha:]]\|^<#--\|\${', 'freemarker']],
  gd: [['^\s*\%(Declare\w\+\|InstallMethod\|BindGlobal\)(\|^#[#Y]', 'gap']], g: [['^\s*\%(Install\w*Method\|Install\w*Function\|DeclareGlobal\w*\|BindGlobal\|Read\w*\)(\|\<\%(function\|local\)\>.*;\=$\|:=', 'gap']],
  gi: [['.', 'gap']], tst: [['^gap>', 'gap'], ['.', 'scilab']],
  sch: [['^\s*(kicad_sch', 'lisp'], ['^\s*<', 'xml'], ['^\s*[;(]', 'scheme']], brd: [['^\s*<', 'xml']],
  gml: [['^\s*<', 'xml'], ['.', 'javascript']], gst: [['^\s*<', 'xml']],
  msg: [['.', 'conf']], srv: [['.', 'conf']], pub: [['^\%(ssh-\|ecdsa-\|sk-\)', 'sshauthorizedkeys']], vcf: [['^BEGIN:VCARD', 'conf'], ['^##', 'tsv']],
  lp: [['^\s*%\|:-\|\.\s*$', 'prolog']], hh: [['^<?hh', 'hack']],
  plt: [['^\s*:-', 'prolog']], pbt: [['^\s*\h\w*\s*[:{]', 'pbtxt']], pri: [['.', 'conf']], hhi: [['.', 'hack']], pat: [['^\s*{', 'json']],
  q: [['\c^\s*\%(select\|insert\|create\|set\|use\|drop\|from\)\s', 'sql']], '1m': [['.', 'nroff']], '3m': [['.', 'nroff']], mdoc: [['.', 'nroff']], '1x': [['.', 'nroff']], '3x': [['.', 'nroff']], '3qt': [['.', 'nroff']],
  latte: [['<\/\=\a\|{\*\|{\%(block\|if\|foreach\|var\|include\|\$\)', 'smarty']],
  j: [['^\s*\.\%(class\|source\|super\|method\|interface\)\>', 'jasmin'], ['^\s*@\%(import\|implementation\|class\)\>', 'objc']],
  tap: [['^\%(TAP version\|1\.\.\d\|\%(not \)\=ok\>\)', 'tap']], ecl: [[':-', 'prolog']],
  workflow: [['^\s*<', 'xml'], ['.', 'hcl']],
}

var endings: dict<string> = {}
var names: dict<string> = {}
def Turned(of: dict<string>): dict<string>
  var to: dict<string> = {}
  for [ft, all] in items(of)
    for e in split(all)
      to[e] = ft
    endfor
  endfor
  return to
enddef

# the type a file has by its content, where its ending is not enough ('' if that settles nothing)
export def Kind(name: string): string
  for [pattern, ft] in get(Within, fnamemodify(name, ':e'), [])
    if match(getline(1, 60), '\C' .. pattern) >= 0
      return ft
    endif
  endfor
  return ''
enddef

# the type of one vim gives none
export def Named(name: string): string
  if empty(endings)
    endings = Turned(Endings)
    names = Turned(Names)
  endif
  var tail = fnamemodify(name, ':t')
  if has_key(names, tail)
    return names[tail]
  endif
  var ft = get(endings, matchstr(tail, '\.\zs[^.]\+\.[^.]\+$'), get(endings, fnamemodify(tail, ':e'), ''))
  if ft ==# 'xml' && getline(1) =~# '^\s*[({]'
    return getline(1) =~# '^\s*(' ? 'conf' : 'json'
  elseif ft ==# 'json' && getline(1) =~# '^\s*\%([#-]\|\h\w*:\)'
    return 'yaml'
  endif
  return ft
enddef
