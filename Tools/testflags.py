#!/usr/bin/env python3
import platform

def get_cflags(language, std, compiler):
    if std == None or len(std) == 0:
        std = "gnu89"
    c_common = "-fdiagnostics-show-option -std=" + std + " -Wno-long-long -Wreturn-type -Wmissing-field-initializers"
    if platform.system() != 'Darwin':
        c_common += " -Wunused-variable"
    else:
        c_common += " -Wno-deprecated-declarations"

    # signed to unsigned conversions warnings, type conversion
    sign_conversion_flags = " -Wconversion -Wsign-conversion"

    if std == "gnu89" or std == "gnu90":
        # gnu89 standard allows declaration after headers
        # use c99 or gnu99 if feature is necessary for using target language
        c_common = c_common + " -Wdeclaration-after-statement"
    cflags = {
             "c":"-Werror " + c_common,
        "csharp":"-Werror " + c_common,
             "d":"-Werror " + c_common,
            "go":"-Werror " + c_common + " -Wno-unused-variable -Wno-declaration-after-statement",
         "guile":"-Werror " + c_common,
          "java":"-Werror " + c_common + " -Wunused-function",
    "javascript":"-Werror " + c_common,
        "kotlin":"-Werror " + c_common + " -Wno-unused-variable",
           "lua":"-Werror " + c_common,
         "ocaml":"-Werror " + c_common,
        "octave":"-Werror " + c_common,
         "perl5":"-Werror " + c_common,
           "php":"-Werror " + c_common,
        "python":"-Werror " + c_common + sign_conversion_flags,
             "r":"-Werror " + c_common,
          "ruby":"-Werror " + c_common + " -Wno-missing-field-initializers -Wno-attribute-warning",
        "scilab":"-Werror " + c_common + " -Wno-unused-variable",
           "tcl":"-Werror " + c_common,
    }
    if compiler == "clang":
        cflags["guile"] += " -Wno-attributes" # -Wno-attributes is for clang LLVM 3.5 and bdw-gc < 7.5 used by guile

    if language not in cflags:
        raise RuntimeError("{} is not a supported language".format(language))

    return cflags[language]

def get_cxxflags(language, std, compiler):
    if std == None or len(std) == 0:
        std = "c++98"
    cxx_common = "-fdiagnostics-show-option -std=" + std + " -Wno-long-long -Wreturn-type -Wmissing-field-initializers -Wdelete-non-virtual-dtor"
    if platform.system() != 'Darwin':
        cxx_common += " -Wunused-variable"
    else:
        cxx_common += " -Wno-deprecated-declarations"

    # not applicable for these languages as headers emit the warning
    if language not in ["octave", "javascript"]:
        cxx_common += " -Wextra-semi"

    cxxflags = {
             "c":"-Werror " + cxx_common,
        "csharp":"-Werror " + cxx_common,
             "d":"-Werror " + cxx_common,
            "go":"-Werror " + cxx_common + " -Wno-unused-variable",
         "guile":"-Werror " + cxx_common,
          "java":"-Werror " + cxx_common + " -Wunused-function",
    "javascript":"-Werror " + cxx_common,
        "kotlin":"-Werror " + cxx_common + " -Wno-unused-variable",
           "lua":"-Werror " + cxx_common,
         "ocaml":"-Werror " + cxx_common,
        "octave":"-Werror " + cxx_common,
         "perl5":"-Werror " + cxx_common,
           "php":"-Werror " + cxx_common,
        "python":"-Werror " + cxx_common,
             "r":"-Werror " + cxx_common,
          "ruby":"-Werror " + cxx_common + " -Wno-missing-field-initializers -Wno-attribute-warning",
        "scilab":"-Werror " + cxx_common + " -Wno-unused-variable",
           "tcl":"-Werror " + cxx_common,
    }
    if compiler == "clang":
        cxxflags["guile"] += " -Wno-attributes" # -Wno-attributes is for clang LLVM 3.5 and bdw-gc < 7.5 used by guile
        cxxflags["r"] += " -Wno-return-type-c-linkage" # The function pointer callbacks are extern "C" and can return C++ types

    if language not in cxxflags:
        raise RuntimeError("{} is not a supported language".format(language))

    return cxxflags[language]

import argparse
parser = argparse.ArgumentParser(description="Display CFLAGS or CXXFLAGS to use for testing the SWIG examples and test-suite.")
parser.add_argument("-l", "--language", required=True, help="set language to show flags for")
flags = parser.add_mutually_exclusive_group(required=True)
flags.add_argument("-c", "--cflags", action="store_true", default=False, help="show CFLAGS")
flags.add_argument("-x", "--cxxflags", action="store_true", default=False, help="show CXXFLAGS")
parser.add_argument("-s", "--std", required=False, help="language standard flags for the -std= option")
parser.add_argument("-C", "--compiler", required=False, help="compiler used (clang or gcc)")
args = parser.parse_args()

if args.cflags:
    get_flags = get_cflags
elif args.cxxflags:
    get_flags = get_cxxflags
else:
    parser.print_help()
    exit(1)

print(get_flags(args.language, args.std, args.compiler))
