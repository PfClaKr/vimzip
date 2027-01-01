# Building vimzip

```sh
git clone --recursive https://github.com/PfClaKr/vimzip && cd vimzip
./build.sh                # on Alpine
CC=musl-gcc ./build.sh    # elsewhere (needs musl-tools)
```

It builds for the machine it runs on: x86-64 or ARM64 (ARM servers, a Raspberry Pi 3 or later with
a 64-bit system).

Versions are pinned in `versions.env`. A weekly workflow opens a pull request with newer ones, and
every push to main publishes a release. `patches/vim` holds fixes and speedups vim does not have yet.
