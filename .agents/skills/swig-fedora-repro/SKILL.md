---
name: swig-fedora-repro
description: 'Reproduce and fix a problem reported on the latest Fedora (ELN, Rawhide or a release), typically caused by a new GCC or target language version not yet in CI or on your machine: the helper Tools/ci-repro/fedora.sh, which builds and tests the working tree with podman, docker or bwrap (no root needed), and choosing the right Fedora release.'
argument-hint: 'Optionally specify the release and failing test, e.g. eln li_std_vector'
---

# Reproducing problems on the latest Fedora

## When to use
- A bug report or pull request mentions Fedora, Koji, Rawhide, ELN or a compiler newer than any you have installed.
- You want to test a change with an unreleased GCC, or a target language version that CI does not have yet.

For a failure in the GitHub Actions Linux jobs, use swig-ci-repro instead.

## Choose the release
The newest Fedora release does not always have the newest compiler. Check rather than assume:

| `--release` | What it is |
|---|---|
| `eln` (default) | Rawhide sources built as the next RHEL. Can have a new GCC before Rawhide does. |
| `rawhide` | The development version of the next Fedora release. |
| `45` | A Fedora release, by number. |

```sh
Tools/ci-repro/fedora.sh --release eln versions
Tools/ci-repro/fedora.sh --release rawhide versions
```

A link to a Koji build in the report shows which one was used: the package release ends in `.eln161` or `.fc46`, and
`root.log` lists the version of every package installed.

## Reproduce, fix and test
`Tools/ci-repro/fedora.sh` uses podman. Use `--container docker` for docker, or `--container bwrap` for bubblewrap,
which most Linux desktops already have and runs without root. The script copies the tracked files of your
working tree, including uncommitted changes, and never writes to the tree. `git add` a new test case first, or it is not
copied. `--help` lists all the options and actions.

```sh
Tools/ci-repro/fedora.sh test li_std_vector                      # python by default
Tools/ci-repro/fedora.sh --languages "python ruby java" test li_std_vector ret_by_value.ctest
Tools/ci-repro/fedora.sh --languages "python ruby" test-suite    # the whole test-suite of each language
Tools/ci-repro/fedora.sh --languages "python ruby" examples      # the examples of each language
Tools/ci-repro/fedora.sh --languages "python ruby" check         # clean, then both of these
Tools/ci-repro/fedora.sh shell                                   # shell in the build directory
```

`versions` shows the compiler version and the version of each target language given by `--languages`. `test-suite` and
`examples` show them too, before they start.

The terminal shows only a summary. The full output is in log files and the path of each one is shown. Use `--verbose` to
see the output as it runs as well. Each line then starts with the language if there is more than one.

1. Run the failing test on unmodified master and check that it fails with the error in the report.
2. Make the fix and run the same command again.
3. Run the test for every language the script supports, with `--languages all`. This is
   every language with the packages it needs in the release: not ocaml or scilab, and D only on Rawhide and the releases.
4. For a change to more than a test case, run `check` for the languages affected.
5. Test your own compilers too, as a fix for a new compiler must still work with the old ones (see swig-test).

Report the release, the compiler version and the results before and after the fix.

To see whether a problem is in SWIG or in the C++ code of a test, compile a reduced case without SWIG:

```sh
Tools/ci-repro/fedora.sh shell g++ -x c++ -std=c++20 -c - -o /dev/null < reduced.cpp
```

## Notes
- `test-suite` and `examples` run the languages in parallel with one make job for each CPU, shared between them. Use
  `--jobs N` to change this. The test-suites of all the languages take about 20 minutes with 16 jobs.
- The first run downloads the image and packages, and builds SWIG, which takes a few minutes. Later runs reuse them.
- `~/.cache/swig-fedora/<release>`, or another directory given by `--cache-dir`, contains the out of source builds of the
  code in the git working directory the script is in, and their logs. `--help` shows the path of that git working
  directory. The podman and docker images are named `swig-fedora`.
- An image is built only for a new release or a different set of languages, in any order. Changing the SWIG sources never
  rebuilds one.
- An image needs 2 to 6 GB. `clean` frees all the disk space used for a release. `--help` explains how to remove a single
  image instead.
- ELN and Rawhide change daily and an image is never updated by itself. Run `update` before concluding that a problem is
  fixed or cannot be reproduced.
- With `--container bwrap` only one user is mapped, so dnf reports an error for a package with files owned by another
  user, such as `cups-filesystem`. The script checks that the packages it needs were installed, so this is harmless.
- To add a target language, add it and its Fedora packages to the lists near the top of the script.
- Ubuntu's development release packages new GCC versions too, as `g++-NN`, and has them in `gcc-snapshot` before that.
