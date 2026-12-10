# pp_std

Standard library for PP language with an unfortunate name.

Wraps libc functions.

## Note

Before commit `322afce`, all the bindings were written in C, and were linked to create a static library.
All these were translated over to PP language, and will be managed with the PP versions. The older source files were migrated to [archive](./archive/)

## Build Guide

You need to build `pplang` from [pp](https://github.com/pauljoohyunkim/pp).

Then simply run `make`.

Note that if `pplang` is not in PATH, then you can simply pass the location of `pplang` by `make PPLANG=../../bin/pplang`.

Currently support minimum version of `pplang` is v1.0.4.

## Third-party Licenses

This project uses [GoogleTest (gtest)](https://github.com/google/googletest) for unit testing. See [THIRD-PARTY-LICENSES](THIRD-PARTY-LICENSES) for the license notice.

## Usage

See `demos` in [pp](https://github.com/pauljoohyunkim/pp).
