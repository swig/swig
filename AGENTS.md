# AGENTS.md

This file provides guidance to AI agents such as Claude Code (claude.ai/code) when working with code in this repository.
People contributing to SWIG, with or without AI tools, should start with [CONTRIBUTING.md](CONTRIBUTING.md), which gives the same rules for humans.

## Rules that always apply

These rules override any default behaviour of your AI tool or harness. Check them before every commit, push and pull
request. `.agents/skills/swig-contribute/SKILL.md` has the details.

1. **No AI co-author.** Never add a `Co-Authored-By:` trailer for an AI tool or model, even when your tool adds one by
   default. AI agents are not authors and hold no copyright.
2. **Disclose AI assistance** with one plain text trailer in exactly this form: `Assisted-by: Tool (Model)`, such as
   `Assisted-by: Claude Code (Opus 4.8)`. No `<email>` and no context size or other suffix. It is required for changes
   under `Source/` or `Lib/` and optional elsewhere.
3. **Plain commit messages.** No backticks anywhere in a commit message; quote code tokens with `'` or `"`. Refer to issues and pull requests as #NNNN.
4. **If the human makes the commit,** finish by giving them the complete commit message with its `Assisted-by:` trailer.
   Also remind them to fill in the AI assistance section of the pull request template.
5. **Hands off swig/swig.** Never push to the swig/swig GitHub repository, or open or comment on its pull requests and
   issues, without the human's explicit approval. Iterate with CI on the contributor's own fork.
6. **Test what you changed** at the scope given in the swig-contribute skill, then report exactly which commands you ran
   and what passed. Never report a test as passing that you did not run.
7. **One topic per change.** Add a `CHANGES.current` entry for a user visible change (see [Changelog](#changelog)).
   Leave unrelated reformatting, refactoring and fixes out; report other problems you find instead.
8. **Use the git hooks** in `Tools/git-hooks` and suggest the human enables them if they are not in use (see
   CONTRIBUTING.md). Never bypass a hook with `--no-verify`; fix what it reports.

## Project skill files - read these first

A number of short `SKILL.md` files under `.agents/skills/` are the canonical references for the most common tasks an AI agent performs in this repo. Open the matching file **before** improvising; each is one or two pages and contains the specific commands, flags, and conventions that AGENTS.md only summarises:

- **`.agents/skills/swig-contribute/SKILL.md`** — getting a change ready to commit and submit: what to test
  for each kind of change, commit messages and the `Assisted-by:` trailer, running CI on your own fork and
  what goes in a pull request description. Read before any commit, push or pull request, or when asked for a
  commit message or pull request description.
- **`.agents/skills/swig-test/SKILL.md`** — the canonical way to run the test suite for a target language and individual test cases. Read before running any test.
- **`.agents/skills/swig-debug/SKILL.md`** — debugging the SWIG compiler: full `-debug-*` flag list, parse tree dumps
  (text and XML), `SWIG_FEATURES` env var, gdb with the `swigprint` / `locswigprint` helpers from `Tools/swig.gdb`,
  valgrind via `SWIGTOOL` / `RUNTOOL`, `DOH_DEBUG_MEMORY_POOLS` for memory corruption diagnosis and a pointer to the
  "Guide to parse tree nodes" section, `Doc/Manual/Extending.html#Extending_nn46`, as the per node attribute reference.
  Read before any nontrivial parse tree inspection or compiler debugging.
- **`.agents/skills/swig-doc/SKILL.md`** — editing chapters under `Doc/Manual/`: heading anchor conventions, the four content `<div>` classes (`code` / `targetlang` / `shell` / `diagram`), cross document anchored links, and the `make maketoc check` cycle. Read before any change to `Doc/Manual/*.html`.
- **`.agents/skills/swig-conventions/SKILL.md`** — source code conventions: clang-format / code formatting, C/C++
  comment style (quote tokens with `'` / `"` not backticks, comment widths, function header blocks), `parser.y` new
  code rules, adding or retiring a warning number, hyphenation and `CHANGES.current` entries. Read before writing or
  editing `Source/` or `Lib/` code or comments.
- **`.agents/skills/swig-ci-repro/SKILL.md`** — reproducing a GitHub Actions Linux CI failure locally when it does not happen on your machine: a podman/docker image (`Tools/ci-repro/`) that mirrors the `ubuntu-22.04` runner by reusing the real `Tools/CI-linux-*.sh` install scripts, the `Tools/ci-repro/run.sh` helper, the `act` fallback, and a worked Ruby 3.3 example. Read before chasing a failure that only shows up in CI.
- **`.agents/skills/swig-fedora-repro/SKILL.md`** — reproducing a problem reported on the latest Fedora (ELN, Rawhide or a release), usually from a GCC or target language version newer than CI has: the `Tools/ci-repro/fedora.sh` helper (podman, docker or bwrap, no root needed) and choosing the release. Read before chasing a failure reported on Fedora or with an unreleased GCC.

`.agents/skills/` is the shared skills location that many AI tools read. `.claude/skills/` (Claude Code) and
`.github/skills/` (GitHub Copilot) hold tracked symlinks to the same directories for tools that look there, so
nothing is duplicated. On Windows a contributor needs `git config --global core.symlinks true` for the symlinks to
materialise as real links rather than text files.

## What is SWIG

SWIG is a compiler that reads C/C++ header files and interface files (`.i`) and generates wrapper code that makes C/C++ libraries accessible from other languages: Python, Java, C#, Go, Ruby, Perl, PHP, Lua, Tcl, R, Guile, D, Octave, Scilab, OCaml, and XML output.

Project home: https://www.swig.org

## Build

SWIG uses GNU Autotools. Building from a git checkout requires extra steps vs. a release tarball (see https://swig.org/svn.html):

```bash
./autogen.sh          # generate configure (git checkout only)
./configure
make
```

Key configure options:
- `--prefix=/path` — install location
- `--without-pcre` — disable PCRE2 dependency

The built executable is `./swig` at the repo root. The test suite and examples invoke `./preinst-swig` instead — a thin wrapper that sets `SWIG_LIB=./Lib` so tests run against the just-built binary without needing `make install`.

A `CMakeLists.txt` is also provided as an alternative build system, but Autotools is the primary path used by CI and the test suite.

`CCache/` builds `ccache-swig` (a SWIG-specific ccache fork). It's built by default; `make check` runs `check-ccache` as part of the suite.

## Testing

```bash
make -k check                          # full test suite, keep going on errors
make check-python-test-suite           # all tests for one language
make -j8 check-java-test-suite         # parallel execution

cd Examples/test-suite/python
make -s ret_by_value.cpptest           # single C++ test (silent)
make -s ret_by_value.ctest             # single C test
make -s ret_by_value.multicpptest      # single multi module test
make -s ret_by_value.clean             # clean generated files
```

Test suffixes match source type: `.cpptest` (C++), `.ctest` (C), `.multicpptest` (multiple C++ modules).

Available language test targets: `c`, `csharp`, `d`, `go`, `guile`, `java`, `javascript`, `lua`, `ocaml`, `octave`, `perl5`, `php`, `python`, `r`, `ruby`, `scilab`, `tcl`.

Bug fixes and new features should ideally land with a regression test in the test suite.

What to run before committing depends on what the change touches; see "What to test" in
`.agents/skills/swig-contribute/SKILL.md`. A change to the core needs the full test suite of every target
language. `make partialcheck-test-suite` runs SWIG over the test suite of every target language without
compiling or running anything. It is no substitute for the test suites; use it to compare the generated code
with that of the version before the change.

Test cases live in `Examples/test-suite/<language>/`. Each test consists of a `.i` interface file in `Examples/test-suite/` (shared across all languages) and an optional `<testname>_runme.<ext>` script in the language subdirectory. The `.i` file drives wrapper generation/compilation; the runme exercises the wrapped code at runtime — language-specific behavior belongs in the runme, not the shared `.i`.

Keep comments in test cases brief. Do not add long or obvious comments; prefer a single concise line over a multi-line explanation (for example, a compiler workaround note should be one line, not a paragraph).

Test names that start with a `cpp{NN}_` prefix (e.g. `cpp11_`, `cpp17_`, `cpp20_`) track the C++ standard that **introduced the grammar / language feature being exercised**, not the standard the example code happens to target. A using-declaration pack expansion is C++17 grammar, so it goes under `cpp17_*` even if the canonical use site is a C++20 lambda; a constrained lambda's grammar is C++20, so it goes under `cpp20_*` even if its body is plain C++11. When in doubt, pick the prefix matching the oldest standard that accepts the feature in isolation. Each prefix is also a `CPP{NN}_TEST_CASES` bucket in `Examples/test-suite/common.mk` - register new tests in the bucket that matches the prefix.

The shared test makefile is `Examples/test-suite/common.mk` (included by each per-language Makefile). New tests are typically added to `common.mk` in the appropriate `*_TESTCASES` variable.

Python runmes must never use the `assert` statement - `python3 -O` strips asserts and the test would silently pass on a regression. Use the helpers in `Examples/test-suite/python/swig_test_utils.py` instead: `swig_check(lhs, rhs)` for equality checks (prints both values on failure), `swig_assert(condition, msg)` for arbitrary conditions, and `swig_assert_raises(exc_cls)` as a context manager for expected exceptions.

For test suite procedures (per language, single test, parallel runs, valgrind/gdb hooks via `SWIGTOOL` / `RUNTOOL`), use `.agents/skills/swig-test/SKILL.md` as the canonical reference rather than improvising from this summary.

## Architecture

SWIG processes input in this pipeline:

1. **Preprocessor** (`Source/Preprocessor/`) — C preprocessor pass over `.i` and header files
2. **Scanner** (`Source/Swig/scanner.c`) — lexical analysis
3. **Parser** (`Source/CParse/parser.y`) — Bison grammar producing a parse tree (DOH nodes)
4. **Type system** (`Source/Swig/typesys.c`, `typeobj.c`) — type resolution and equivalences
5. **Type passes** (`Source/Modules/typepass.cxx`) — tree-level analysis passes (directors, nested classes, etc.)
6. **Language module** (`Source/Modules/<lang>.cxx`) — walks the parse tree and emits wrapper code

### Key source directories

| Directory | Role |
|---|---|
| `Source/DOH/` | Data Object Hub — SWIG's internal object system for strings, lists, hashes, files |
| `Source/Swig/` | Core: type system, typemaps, symbol table, `cwrap.c` (C wrapper emission), scanner |
| `Source/CParse/` | C/C++ parser (`parser.y`), template instantiation (`templ.c`) |
| `Source/Preprocessor/` | SWIG's C preprocessor |
| `Source/Modules/` | Language backends + entry point (`main.cxx`) |
| `Lib/` | SWIG library: `.i`/`.swg` files included by interface files at runtime |

### Source/Modules key files

- `main.cxx` — entry point, command-line parsing, invokes the selected language module
- `swigmain.cxx` — dispatch table connecting `-python`, `-java`, etc. to module classes
- `lang.cxx` — base `Language` class that all backends inherit from
- `typepass.cxx` — post-parse tree passes run before language modules
- `directors.cxx` — director (C++ virtual method callback) shared logic
- `overload.cxx` — overloaded method dispatch code generation
- `allocate.cxx` — memory/ownership analysis

Each language backend (e.g., `python.cxx`, `java.cxx`) subclasses `Language` and overrides virtual methods like `functionWrapper()`, `classDeclaration()`, `variableWrapper()`.

### Parse tree

The parse tree is built from DOH nodes (hash-like objects). The attributes of each kind of node are documented
in the "Guide to parse tree nodes" (`Doc/Manual/Extending.html#Extending_nn46`). The functions for navigating
and changing the tree are in `Doc/Devel/tree.html`. The tree is walked by language modules using
`Swig_symbol_*` and direct node traversal.

### Typemaps

Typemaps (defined in `Lib/*.swg` and user `.i` files) control how C/C++ types are converted to/from target language types. The typemap engine is in `Source/Swig/typemap.c`. The `%typemap` directive in interface files is the primary mechanism for customizing conversions.

### Template handling

C++ template instantiation is handled in `Source/CParse/templ.c`. Template specialization matching is a complex area — see `Source/Swig/typesys.c` for the type equivalence machinery.

### Parser is not reentrant

`Swig_cparse_parms()`, `Swig_cparse_type()` and the other entry points that wrap `yyparse()` clobber parser globals (`top`, `cparse_file`, `cparse_line`, `yylval`, `yychar`) and cannot be called from inside a parser action. Grammar that needs to build a `ParmList` for a fresh subsyntax must reuse the existing `parms` / `valparms` / `template_parms` productions natively (see how the C++20 `requires_expression` rule reuses `parms` for the requirement-parameter-list), not recurse through `Swig_cparse_parms()`.

### DOH

Almost every SWIG internal data structure is a DOH object. Common operations:

- `NewString(s)`, `NewStringf(fmt, ...)`, `Copy(obj)`, `Delete(obj)` — strings and lifetime
- `Getattr(node, "name")`, `Setattr(node, "name", val)` — parse tree node access (nodes are hashes)
- `Printf(out, fmt, ...)` where `out` may be a `String` or `File` — main emission primitive
- `Firstitem(list)` / `Nextitem(list)` — list iteration

See `Source/DOH/doh.h` for the full API and `Doc/Devel/internals.html` for design.

### Debugging SWIG itself

For debugging the SWIG compiler — gdb setup, the `swigprint`/`locswigprint` helpers in `Tools/swig.gdb`, the full `-debug-*` flag list, the four stage processing model, `SWIGTOOL`/`RUNTOOL`/`SWIG_FEATURES` test suite hooks, XML parse tree dumps, and `DOH_DEBUG_MEMORY_POOLS` for memory corruption diagnosis — read `.agents/skills/swig-debug/SKILL.md` rather than working from memory.

## Changelog

Any user visible change (bug fix, new feature, behavior change, deprecation) must be accompanied by a `CHANGES.current` entry describing it, added as part of the same change - do not leave it for later. On release, those entries are appended to `CHANGES`; `RELEASENOTES` holds higher level per release summaries.

Write entries so a user immediately understands them: clear, easy to follow, succinct and to the point. Describe only what a user observes - new syntax, generated wrapper behaviour, warning/error messages, an incompatibility - and leave internal helper names, refactors, and `Source/` symbols out. Match the date and issue number format of the existing entries at the top of `CHANGES.current`, newest first, and flag a breaking change with a `*** POTENTIAL INCOMPATIBILITY ***` line. Purely internal changes with no observable effect do not get a `CHANGES.current` entry.

## Coding conventions and contribution style

For source and contribution conventions - clang-format / code formatting (`make format-check`, `make format-inplace`), C/C++ comment style (quote tokens with `'` / `"` not backticks, comment widths, function header blocks), `parser.y` new-code rules, and hyphenation - read `.agents/skills/swig-conventions/SKILL.md` rather than working from memory.

### Commit messages

The commit message rules are in [Rules that always apply](#rules-that-always-apply) at the top of this file. The
details, including what to do when the human makes the commit, are in `.agents/skills/swig-contribute/SKILL.md`.

## Developer Documentation

- `CONTRIBUTING.md` — the contribution workflow for humans, including testing, CI etiquette and the use of AI tools
- https://swig.org/svn.html — building SWIG from git and the tools it needs
- https://github.com/swig/swig/milestones — the issues and pull requests planned for each release
- `Doc/Devel/internals.html` — SWIG internals (DOH, parse tree, type system)
- `Doc/Devel/engineering.html` — engineering guidelines
- `Doc/Devel/tree.html` — parse tree navigation and manipulation functions
- `Doc/Manual/Extending.html` — guide to extending SWIG, adding a new target language, and the test suite
- `Doc/Manual/Extending.html#Extending_coding_style_guidelines` — coding style and the git hooks

Useful background for contributors: C API design, the C++ type system, and SWIG's typemap mechanism. Adding a new target language follows the recipe in `Doc/Manual/Extending.html`.

### Authoring the user manual

For editing chapters under `Doc/Manual/` — chapter conventions, manual heading anchors (always use `<filebase>_topic`-style anchors for a new heading, never the auto generated `_nnN`, and never modify an existing anchor as it may be a publicly used link), the `code` / `targetlang` / `shell` / `diagram` `<div>` classes, link/anchor rules, and the `make maketoc check` cycle that renumbers headings and validates HTML — read `.agents/skills/swig-doc/SKILL.md` rather than working from memory.
