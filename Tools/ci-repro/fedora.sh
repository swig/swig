#!/bin/bash
# Build and test the SWIG working tree on Fedora ELN, Rawhide or a Fedora release.
#
# Fedora ELN and Rawhide have newer compilers and target languages than any CI
# runner, so problems with them are often reported from Fedora first.
#
# The code tested is the git working directory that this script is in, whatever the
# current directory. The tracked files, including uncommitted changes, are copied to the
# cache directory before each run and the git working directory is never written to.
#
# Usage:
#   Tools/ci-repro/fedora.sh [OPTION ...] ACTION
#
# Options:
#   --release R      eln (default), rawhide or a release number, such as 45
#   --languages "L ..."
#                    target languages in any order, or all (default: python):
#                    c csharp d go guile java javascript lua octave perl5 php
#                    python r ruby tcl
#                    ELN has no D compiler. Fedora does not have scilab, nor the
#                    camlp4 that SWIG needs for ocaml.
#   --std S          C++ standard, such as c++20 (default: the compiler's own)
#   --jobs N         number of parallel make jobs, shared between the languages
#                    (default: the number of CPUs)
#   --container C    podman (default), docker or bwrap (bubblewrap), which needs
#                    neither root nor a container tool
#   --cache-dir D    where to store builds and logs (default: ~/.cache/swig-fedora),
#                    but not images and containers, see Cache directory below
#   --verbose        show the output of everything as it runs, as well as logging it
#
# Actions:
#   versions                   show the compiler and target language versions
#   build                      build swig
#   test NAME[.SUFFIX] ...     run tests, the default suffix is cpptest
#   test-suite                 run the whole test-suite of each language
#   examples                   run the examples of each language
#   check                      clean, then run the examples and test-suite of each
#                              language
#   shell [COMMAND ...]        run a command, default bash, in the build directory
#   update                     get the latest packages for the release
#   clean                      free the disk space used for the release, by removing
#                              its images, builds and logs for every language
#
# Examples:
#   Tools/ci-repro/fedora.sh --languages "python ruby" test li_std_vector ret_by_value.ctest
#   Tools/ci-repro/fedora.sh --languages "python ruby" test-suite
#   Tools/ci-repro/fedora.sh --languages "python ruby" examples
#   Tools/ci-repro/fedora.sh --languages "python ruby" check
#   Tools/ci-repro/fedora.sh --languages all versions
#   Tools/ci-repro/fedora.sh shell g++ -x c++ -c - -o /dev/null < reduced.cpp
#
# When the image is built (podman and docker):
#   An image has the compiler and the packages for one set of languages. It does not
#   contain SWIG. Its tag is the release and a checksum of the list of packages, such
#   as swig-fedora:eln-2432237192, and it is built only if there is no image with that
#   tag. So:
#   - Changing the SWIG sources, --std or --jobs never rebuilds an image.
#   - The first use of a release or of a different set of languages builds one. The
#     order of the languages does not matter.
#   - An image is never updated by itself. Use update, with the same --release and
#     --languages, to replace it with one that has the latest packages.
#
# Cache directory:
#   ~/.cache/swig-fedora, or the one given by --cache-dir, contains the out of source
#   builds of the code in the git working directory. There is one for each git working
#   directory, --std and set of languages, in RELEASE/work-NAME-CHECKSUM, where NAME is
#   the last part of the path of the git working directory. It contains:
#     src       copy of the tracked files in the git working directory
#     build     out of source build of src, where the tests and examples are run
#     *.log     output of each step
#   Only what changed since the last run is built again. Edit the files in the git
#   working directory, not the copy in src, which is overwritten by each run.
#   Images and containers are not in the cache directory. podman and docker keep them in
#   their own storage, which podman info or docker info shows. Only bwrap, which has no
#   images, uses the cache directory for the Fedora system too, in RELEASE/root.
#
# Disk space:
#   An image needs about 2 GB for one language and 6 GB for all of them. There is one
#   for each set of languages used. Containers are removed when they finish.
#   - To remove everything for a release, use clean. This includes the image downloaded
#     from Fedora. Everything is downloaded and built again when next needed:
#       Tools/ci-repro/fedora.sh --release eln clean
#   - To remove only the image for one set of languages, which clean cannot do, find its
#     tag and remove it with podman, or the same commands with docker:
#       podman images swig-fedora
#       podman rmi swig-fedora:TAG
#   docker also keeps a build cache, which docker builder prune removes.
#   bwrap has no images. The packages for every language used are installed in the cache
#   directory instead, and clean removes them.
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

usage() {
  sed -n '2,/^set /{/^set /d;s/^# \{0,1\}//;p}' "${BASH_SOURCE[0]}"
  echo
  echo "Git working directory used by this script:"
  echo "  $REPO"
}
die() { echo "$*" >&2; exit 2; }

RELEASE=eln
LANGS=python
STD=
JOBS=$(nproc)
CONTAINER=podman
CACHE_DIR=~/.cache/swig-fedora
VERBOSE=
ACTION=
while [ $# -gt 0 ]; do
  case "$1" in
    --release|--languages|--std|--jobs|--container|--cache-dir) [ $# -gt 1 ] || die "$1 needs a value" ;;
  esac
  case "$1" in
    --release)   RELEASE=$2;   shift 2 ;;
    --languages) LANGS=$2;     shift 2 ;;
    --std)       STD=$2;       shift 2 ;;
    --jobs)      JOBS=$2;      shift 2 ;;
    --container) CONTAINER=$2; shift 2 ;;
    --cache-dir) CACHE_DIR=$2; shift 2 ;;
    --verbose)   VERBOSE=1;    shift ;;
    -h|--help) usage; exit 0 ;;
    versions|build|test|test-suite|examples|check|shell|update|clean) ACTION=$1; shift; break ;;
    *) die "unknown option or action: $1" ;;
  esac
done
[ -n "$ACTION" ] || { usage; exit 2; }
case "$ACTION" in
  test|shell) ;;
  *) [ $# -eq 0 ] || die "unexpected argument after $ACTION: $1 (options go before the action and only one action can be given)" ;;
esac

[[ $JOBS =~ ^[1-9][0-9]*$ ]] || die "--jobs needs a number, not: $JOBS"

case "$RELEASE" in
  eln)            REPOSITORY=fedora/eln;    TAG=latest ;;
  rawhide|[0-9]*) REPOSITORY=fedora/fedora; TAG=$RELEASE ;;
  *) die "unknown release: $RELEASE" ;;
esac

# Every language that SWIG supports and that the release has the packages for.
ALL_LANGUAGES="c csharp go guile java javascript lua octave perl5 php python r ruby tcl"
[ "$RELEASE" = eln ] || ALL_LANGUAGES+=" d"
[[ " $LANGS " != *" all "* ]] || LANGS=$ALL_LANGUAGES
# Sort so that the same languages in any order use the same image and build.
LANGS=$(printf '%s\n' $LANGS | LC_ALL=C sort -u | paste -sd ' ')
[ -n "$LANGS" ] || die "--languages needs at least one language"

PACKAGES="gcc gcc-c++ make autoconf automake libtool bison gawk diffutils findutils which file pcre2-devel boost-devel python3"
for lang in $LANGS; do
  case "$lang" in
    c)      ;;
    csharp) PACKAGES+=" mono-devel" ;;
    d)
      [ "$RELEASE" != eln ] || die "Fedora ELN has no D compiler, use --release rawhide"
      PACKAGES+=" ldc" ;;
    go)     PACKAGES+=" golang" ;;
    guile)  PACKAGES+=" guile30-devel" ;;
    javascript) PACKAGES+=" javascriptcoregtk4.1-devel" ;;
    java)   PACKAGES+=" java-devel" ;;
    lua)    PACKAGES+=" lua lua-devel" ;;
    octave) PACKAGES+=" octave-devel" ;;
    perl5)  PACKAGES+=" perl-interpreter perl-devel perl-Devel-Peek perl-ExtUtils-MakeMaker perl-Test-Simple" ;;
    php)    PACKAGES+=" php-cli php-devel" ;;
    python) PACKAGES+=" python3-devel" ;;
    r)      PACKAGES+=" R-core-devel" ;;
    ruby)   PACKAGES+=" ruby ruby-devel" ;;
    tcl)    PACKAGES+=" tcl tcl-devel" ;;
    *) die "no Fedora packages are listed for language: $lang" ;;
  esac
done

case "$CONTAINER" in
  podman|docker|bwrap) ;;
  *) die "unknown container: $CONTAINER" ;;
esac
command -v "$CONTAINER" >/dev/null || die "$CONTAINER not found - install it or choose another with --container"

mkdir -p "$CACHE_DIR"
CACHE=$(cd "$CACHE_DIR" && pwd)/$RELEASE
ROOT=$CACHE/root
# One build directory for each working tree, compiler standard and set of languages.
WORK=$CACHE/work-$(basename "$REPO")-$(echo "$REPO $STD $LANGS" | cksum | cut -d' ' -f1)
IMG=swig-fedora:$RELEASE-$(echo "$PACKAGES" | cksum | cut -d' ' -f1)

# Run a command with its output in a log file, and on the terminal too if verbose.
logged() {
  local log=$1
  shift
  if [ -n "$VERBOSE" ]; then "$@" 2>&1 | tee "$log"; else "$@" >"$log" 2>&1; fi
}

# Give up after a command run by logged fails.
die_logged() {
  [ -n "$VERBOSE" ] || tail -20 "$1" >&2
  die "$2, see $1"
}

# ---- bwrap: the image is unpacked in $ROOT and dnf installs packages into it

# Download and unpack the official image, checking the sha256 of each part.
unpack_image() {
  echo ">> downloading quay.io/$REPOSITORY:$TAG"
  rm -rf "$ROOT.tmp"
  mkdir -p "$ROOT.tmp"
  python3 - "$REPOSITORY" "$TAG" "$ROOT.tmp" <<'PYTHON'
import hashlib, json, platform, subprocess, sys, urllib.request
repository, tag, root = sys.argv[1:]
arch = {"x86_64": "amd64", "aarch64": "arm64"}.get(platform.machine(), platform.machine())
types = ["application/vnd.oci.image.index.v1+json", "application/vnd.oci.image.manifest.v1+json",
         "application/vnd.docker.distribution.manifest.list.v2+json",
         "application/vnd.docker.distribution.manifest.v2+json"]

def get(kind, name):
    request = urllib.request.Request("https://quay.io/v2/%s/%s/%s" % (repository, kind, name),
                                     headers={"Accept": ", ".join(types)})
    data = urllib.request.urlopen(request, timeout=60).read()
    if name.startswith("sha256:") and hashlib.sha256(data).hexdigest() != name[7:]:
        sys.exit("wrong checksum for " + name)
    return data

manifest = json.loads(get("manifests", tag))
if "manifests" in manifest:
    digest = [m["digest"] for m in manifest["manifests"] if m["platform"]["architecture"] == arch][0]
    manifest = json.loads(get("manifests", digest))
for layer in manifest["layers"]:
    subprocess.run(["tar", "-xzf", "-", "-C", root, "--no-same-owner", "--exclude=dev/*"],
                   input=get("blobs", layer["digest"]), check=True)
PYTHON
  # Some directories in the image are not writable, even by their owner.
  chmod -R u+rwX "$ROOT.tmp"
  mkdir -p "$ROOT.tmp/work"
  mv "$ROOT.tmp" "$ROOT"
}

bwrap_run() {
  "$CONTAINER" --unshare-user --uid 0 --gid 0 --unshare-pid --unshare-ipc --die-with-parent \
    --bind "$ROOT" / --dev /dev --proc /proc --tmpfs /tmp --bind "$WORK" /work \
    --ro-bind "$(readlink -f /etc/resolv.conf)" /etc/resolv.conf \
    --clearenv --setenv PATH /usr/bin:/usr/sbin --setenv HOME /work --setenv LANG C.UTF-8 \
    --setenv TERM "${TERM:-dumb}" --chdir /work "$@"
}

# Only one user is mapped, so a package with files owned by another user fails
# to install and dnf reports an error. Check for the packages needed instead.
bwrap_install() {
  bwrap_run rpm -q --whatprovides $PACKAGES >/dev/null 2>&1 && return
  echo ">> installing packages, see $CACHE/dnf.log"
  logged "$CACHE/dnf.log" bwrap_run dnf -y --setopt=install_weak_deps=False install $PACKAGES || true
  bwrap_run rpm -q --whatprovides $PACKAGES >"$CACHE/rpm.log" 2>&1 || {
    grep 'no package provides' "$CACHE/rpm.log" >&2
    die "could not install all of the packages, see $CACHE/dnf.log and $CACHE/rpm.log"
  }
}

# ---- podman and docker: the packages are installed in an image

build_image() {
  echo ">> building image $IMG with $CONTAINER, see $CACHE/image.log"
  logged "$CACHE/image.log" "$CONTAINER" build "$@" -t "$IMG" - <<DOCKERFILE || die_logged "$CACHE/image.log" "image build failed"
FROM quay.io/$REPOSITORY:$TAG
RUN dnf -y --setopt=install_weak_deps=False install $PACKAGES && dnf clean all
DOCKERFILE
}

container_run() {
  local options=(-i) mount=
  if [ -t 0 ] && [ -t 1 ]; then options+=(-t); fi
  # podman needs :Z to relabel the mount for SELinux and keep-id to map the user.
  if [ "$CONTAINER" = podman ]; then options+=(--userns=keep-id); mount=:Z; fi
  "$CONTAINER" run --rm "${options[@]}" -u "$(id -u):$(id -g)" -e HOME=/work \
    -v "$WORK":/work$mount -w /work "$IMG" "$@"
}

# ---- common

run() { if [ "$CONTAINER" = bwrap ]; then bwrap_run "$@"; else container_run "$@"; fi; }

prepare() {
  mkdir -p "$WORK/src"
  if [ "$CONTAINER" = bwrap ]; then
    [ -d "$ROOT" ] || unpack_image
    bwrap_install
  else
    "$CONTAINER" image inspect "$IMG" >/dev/null 2>&1 || build_image
  fi
}

# Copy the tracked files, keeping their times so that the build is incremental.
copy_source() {
  git -C "$REPO" ls-files -z --deduplicate | (cd "$REPO" && while IFS= read -r -d '' f; do
    if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
  done) | tar -C "$REPO" --null -T - -cf - | tar -C "$WORK/src" -xf -
}

configure_swig() {
  local with=
  for lang in $LANGS; do
    with+=" --with-$lang"
    # Fedora adds the version to the name, so configure does not find it.
    [ "$lang" != guile ] || with+=" --with-guile-config=/usr/bin/guile-config3.0"
  done
  copy_source
  echo ">> configuring swig, see $WORK/configure.log"
  logged "$WORK/configure.log" run bash -c "set -e
    cd /work/src
    [ -x configure ] && [ ! configure.ac -nt configure ] || ./autogen.sh
    mkdir -p /work/build && cd /work/build
    if [ -f Makefile ] && [ ! ../src/configure -nt Makefile ]; then
      echo 'already configured, see /work/build/config.log'
    else
      ../src/configure --without-alllang $with ${STD:+CXXFLAGS=-std=$STD}
    fi" </dev/null || die_logged "$WORK/configure.log" "configure failed"
  for lang in $LANGS; do
    grep -qE "^skip-$lang[[:space:]]*= test -n \"\"" "$WORK/build/Makefile" ||
      echo "WARNING: configure disabled $lang, see $WORK/configure.log"
  done
}

build_swig() {
  configure_swig
  echo ">> building swig, see $WORK/build.log"
  logged "$WORK/build.log" run make -C /work/build -j"$JOBS" </dev/null || die_logged "$WORK/build.log" "build failed"
}

show_compiler_version() { run bash -c 'cat /etc/redhat-release; g++ --version | head -1' </dev/null; }

# Run make targets that show version information.
show_versions() { run make -s --no-print-directory -C /work/build "$@" </dev/null 2>&1; }

# Filter that shows which language the output is from, when there is more than one.
label() { if [ "$(wc -w <<<"$LANGS")" -gt 1 ]; then sed -u "s/^/$1: /"; else cat; fi; }

# Run tests for one language, with a summary in a results file.
test_language() {
  local lang=$1 t log
  local results=$WORK/$lang.results
  shift
  : >"$results"
  for t in "$@"; do
    case "$t" in *.*test) ;; *) t=$t.cpptest ;; esac
    log=$WORK/$lang.$t.log
    if logged "$log" run make -s -C "/work/build/Examples/test-suite/$lang" "$t" ${STD:+CXXFLAGS=-std=$STD} </dev/null; then
      echo "PASS $lang $t, see $log" >>"$results"
    else
      echo "FAIL $lang $t, see $log" >>"$results"
      { grep -m 5 -E 'error|Error' "$log" || tail -5 "$log"; } | sed 's/^/  /' >>"$results"
    fi
  done
}

case "$ACTION" in
  versions)
    prepare; show_compiler_version; configure_swig
    show_versions check-versions ;;
  build) prepare; show_compiler_version; build_swig ;;
  test)
    [ $# -gt 0 ] || die "test: give one or more test names, e.g. li_std_vector"
    prepare; show_compiler_version; build_swig
    # Run the languages in parallel and show the results of each one together.
    for lang in $LANGS; do
      while [ "$(jobs -pr | wc -l)" -ge "$JOBS" ]; do wait -n || true; done
      test_language "$lang" "$@" | label "$lang" &
    done
    wait
    for lang in $LANGS; do cat "$WORK/$lang.results"; done
    ! (cd "$WORK" && printf '%s.results\0' $LANGS | xargs -0 grep -q '^FAIL ') ;;
  test-suite|examples|check)
    prepare; show_compiler_version; build_swig
    show_versions $(printf 'check-%s-version ' $LANGS) || true
    steps=$ACTION
    if [ "$ACTION" = check ]; then
      steps="examples test-suite"
      echo ">> cleaning, see $WORK/clean.log"
      logged "$WORK/clean.log" run make -k -C /work/build -j"$JOBS" \
        $(printf 'clean-%s-examples ' $LANGS) $(printf 'clean-%s-test-suite ' $LANGS) </dev/null ||
        die_logged "$WORK/clean.log" "clean failed"
    fi
    if [ -n "$VERBOSE" ]; then exec 3>&1; else exec 3>/dev/null; fi
    recipe=
    for step in $steps; do
      for lang in $LANGS; do
        rm -f "$WORK/$lang.$step.ok"
        echo ">> running $lang $step, see $WORK/$lang.$step.log"
      done
      if [ -n "$VERBOSE" ]; then
        output="2>&1 | tee /work/\$@.$step.log"
        [ "$(wc -w <<<"$LANGS")" -eq 1 ] || output+=" | sed -u 's/^/\$@: /'"
      else
        output=">/work/\$@.$step.log 2>&1"
      fi
      recipe+=$'\t'"-@\$(MAKE) -C /work/build check-\$@-$step ${STD:+CXXFLAGS=-std=$STD} $output && touch /work/\$@.$step.ok"$'\n'
    done
    # Run the languages in parallel, sharing the number of jobs between them. The
    # steps for one language are run in turn, as they can build the same files.
    run make -k -j"$JOBS" -f - $LANGS <<MAKEFILE >&3 2>&1 || true
SHELL = /bin/bash
.SHELLFLAGS = -o pipefail -c
$LANGS:
$recipe
.PHONY: $LANGS
MAKEFILE
    status=0
    for lang in $LANGS; do
      for step in $steps; do
        log=$WORK/$lang.$step.log
        # make succeeds, but does nothing, for a language that configure disabled.
        if [ -e "$WORK/$lang.$step.ok" ] && ! grep "^skipping $lang " "$log"; then
          echo "PASS $lang $step, see $log"
        else
          status=1
          echo "FAIL $lang $step, see $log"
          grep -oE '[A-Za-z0-9_/]+\.(cpptest|ctest|multicpptest|actionexample)\] Error' "$log" | sed 's/\] Error//;s/^/  /' | sort -u || true
        fi
      done
    done
    exit $status ;;
  shell)
    prepare
    mkdir -p "$WORK/build"
    [ $# -gt 0 ] || set -- bash
    run bash -c 'cd /work/build && exec "$@"' bash "$@" ;;
  update)
    if [ "$CONTAINER" = bwrap ]; then
      prepare
      echo ">> updating packages, see $CACHE/dnf.log"
      logged "$CACHE/dnf.log" bwrap_run dnf -y --setopt=install_weak_deps=False upgrade --refresh ||
        echo "dnf reported an error, see $CACHE/dnf.log"
    else
      mkdir -p "$WORK/src"
      old=$("$CONTAINER" image inspect -f '{{.Id}}' "$IMG" 2>/dev/null || true)
      build_image --pull --no-cache
      # The new image has taken over the name of the old one, so remove the old one.
      [ -z "$old" ] || "$CONTAINER" rmi "$old" >/dev/null || true
    fi
    show_compiler_version ;;
  clean)
    [ ! -d "$CACHE" ] || { chmod -R u+rwX "$CACHE"; rm -rf "$CACHE"; }
    if [ "$CONTAINER" != bwrap ]; then
      "$CONTAINER" images -q --filter "reference=swig-fedora:$RELEASE-*" | sort -u | xargs -r "$CONTAINER" rmi
      ! "$CONTAINER" image inspect "quay.io/$REPOSITORY:$TAG" >/dev/null 2>&1 || "$CONTAINER" rmi "quay.io/$REPOSITORY:$TAG"
    fi ;;
esac
