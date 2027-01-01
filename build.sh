#!/bin/sh
# Build dist/vimzip-linux-ARCH.{zip,tar.gz} for the machine it runs on (x86_64 or aarch64)
set -eu
cd "$(dirname "$0")"
R=$PWD
D=$R/build/vimzip
N=vimzip-linux-$(scripts/arch.sh)
rm -rf "$D" && mkdir -p "$D" "$R/dist"

scripts/build-vim.sh "$D"
scripts/fetch.sh "$D"

for p in pack/vimzip/start/*/; do
  cp -r "$p" "$D/pack/vimzip/start/"
done
find "$D/pack" -depth \( -name .git -o -name .github -o -name test -o -name tests \) -exec rm -rf {} +
cp vimrc "$D/vimrc"
# not used here: the tutor and non-UTF-8 spell files
rm -rf "$D/runtime/tutor" "$D"/runtime/spell/*.ascii.* "$D"/runtime/spell/*.latin1.*
cp vim install.sh update.sh ssh.sh LICENSE "$D/"
# the release it is (update.sh compares it), dev when built here
echo "${VIMZIP_VERSION:-dev}" > "$D/VERSION"
cp vimzip-files vimzip-tags vimzip-ctags vimzip-lsp "$D/bin/"
# pictures and PDF text for vim (see "images and PDFs" in the vimrc)
(cd tools/vimzip-view && CGO_ENABLED=0 GOTOOLCHAIN=local go build -trimpath -buildvcs=false -ldflags="-s -w" -o "$D/bin/vimzip-view" .)
cp -r after autoload colors themes "$D/"

# smoke test + help tags (iconv() gives the text back as it is when it cannot convert it)
VIMZIP=$D VIMRUNTIME=$D/runtime "$D/bin/vim" -u "$D/vimrc" -i NONE -es \
  -c 'helptags ALL' -c 'if !exists(":ALEInfo") | cquit | endif' \
  -c 'if iconv("\uac00", "utf-8", "cp949") ==# "\uac00" | cquit | endif' -c 'qa!'
"$D/bin/vim" --version | head -n 2
# (the downloaded ones run here too: not another architecture's)
for b in ctags fzf shellcheck rg; do "$D/bin/$b" --version >/dev/null; done

cd "$R/build"
rm -f "$R/dist/$N".*
zip -qr9 "$R/dist/$N.zip" vimzip
tar -cf - vimzip | gzip -9 > "$R/dist/$N.tar.gz"
(cd "$R/dist" && sha256sum "$N.tar.gz" > "$N.tar.gz.sha256")
ls -l "$R/dist/$N".*
