/* -----------------------------------------------------------------------------
 * This file is part of SWIG, which is licensed as a whole under version 3
 * (or any later version) of the GNU General Public License. Some additional
 * terms also apply to certain portions of SWIG. The full details of the SWIG
 * license and copyrights can be found in the LICENSE and COPYRIGHT files
 * included with the SWIG source code as distributed by the SWIG developers
 * and at https://www.swig.org/legal.html.
 *
 * templ.c
 *
 * Expands a template into a specialized version.
 * ----------------------------------------------------------------------------- */

#include "swig.h"
#include "cparse.h"
#include <ctype.h>

static int template_debug = 0;

const char *baselists[3];

void SwigType_template_init(void) {
  baselists[0] = "baselist";
  baselists[1] = "protectedbaselist";
  baselists[2] = "privatebaselist";
}

void Swig_cparse_debug_templates(int x) {
  template_debug = x;
}

/* -----------------------------------------------------------------------------
 * add_parms()
 *
 * Add the value and type of each parameter into patchlist and typelist
 * (List of String/SwigType) for later template parameter substitutions.
 * ----------------------------------------------------------------------------- */

static void add_parms(ParmList *p, List *patchlist, List *typelist, int is_pattern) {
  while (p) {
    SwigType *ty = Getattr(p, "type");
    SwigType *val = Getattr(p, "value");
    Append(typelist, ty);
    if (is_pattern) {
      /* Typemap patterns are not simple parameter lists.
       * Output style ("out", "ret" etc) typemap names can be
       * qualified names and so may need template expansion */
      SwigType *name = Getattr(p, "name");
      Append(typelist, name);
    }
    Append(patchlist, val);
    p = nextSibling(p);
  }
}

/* -----------------------------------------------------------------------------
 * expand_variadic_parms()
 *
 * Expand variadic parameter in the parameter list stored as attribute in n. For example:
 *   template <typename... T> struct X : { X(T&... tt); }
 *   %template(XABC) X<A,B,C>;
 * inputs for the constructor parameter list will be for attribute = "parms":
 *   Getattr(n, attribute)   : v.r.T tt
 *   unexpanded_variadic_parm: v.typename T
 *   expanded_variadic_parms : A,B,C
 * results in:
 *   Getattr(n, attribute)   : r.A,r.B,r.C
 * that is, template is expanded as: struct XABC : { X(A&,B&,C&); }
 * Note that there are no parameter names are in the expanded parameter list.
 * Nothing happens if the parameter list has no variadic parameters.
 *
 * Explicit template arguments fill the first pack ([temp.arg.explicit]/9), so a parameter expanded from a later pack of
 * the same template, one after 'unexpanded_variadic_parm', is dropped; another template's pack is left alone.
 * ----------------------------------------------------------------------------- */

static void expand_variadic_parms(Node *n, const char *attribute, Parm *unexpanded_variadic_parm, ParmList *expanded_variadic_parms) {
  Parm *pack;
  for (pack = ParmList_find_variadic_parm(unexpanded_variadic_parm, 0); pack; pack = ParmList_find_variadic_parm(nextSibling(pack), 0)) {
    ParmList *p = Getattr(n, attribute);
    int variadic_pos = 0;
    /* The parm expanding this pack, not just the first variadic one, which may belong to a member template */
    Parm *variadic = ParmList_find_pack_expansion(p, Getattr(pack, "name"), &variadic_pos);
    if (!variadic)
      continue;
    if (pack != unexpanded_variadic_parm) {
      Setattr(n, attribute, ParmList_replace_at(p, variadic_pos, 0));
    } else {
      SwigType *type = Getattr(variadic, "type");
      String *name = Getattr(variadic, "name");
      String *unexpanded_name = Getattr(pack, "name");
      ParmList *expanded = CopyParmList(expanded_variadic_parms);
      Parm *ep = expanded;
      int i = 0;
      while (ep) {
        SwigType *newtype = Copy(type);
        SwigType_del_variadic(newtype);
        Replaceid(newtype, unexpanded_name, Getattr(ep, "type"));
        Setattr(ep, "type", newtype);
        Setattr(ep, "name", name ? NewStringf("%s%d", name, ++i) : 0);
        /* The expanded parms are copies of the template arguments, which carry no file or line of their own,
         * so take the declaration's - a diagnostic issued for one of these parms has nowhere else to point. */
        Setfile(ep, Getfile(n));
        Setline(ep, Getline(n));
        ep = nextSibling(ep);
      }
      /* Splice the expanded list into p in place of the variadic parm.  Function parameter
       * lists can hold parms after a pack when those trailing parms come from C++20 abbreviated
       * 'auto' (the trailing parms must be deducible at call time), so the splice must preserve
       * everything after the variadic. */
      Setattr(n, attribute, ParmList_replace_at(p, variadic_pos, expanded));
    }
  }
}

/* -----------------------------------------------------------------------------
 * expand_parms()
 *
 * Expand variadic parameters in parameter lists and add parameters to patchlist
 * and typelist for later template parameter substitutions.
 * ----------------------------------------------------------------------------- */

static void expand_parms(Node *n, const char *attribute, Parm *unexpanded_variadic_parm, ParmList *expanded_variadic_parms, List *patchlist, List *typelist,
                         int is_pattern) {
  ParmList *p;
  expand_variadic_parms(n, attribute, unexpanded_variadic_parm, expanded_variadic_parms);
  p = Getattr(n, attribute);
  add_parms(p, patchlist, typelist, is_pattern);
}

/* -----------------------------------------------------------------------------
 * cparse_template_expand()
 *
 * Expands a template node into a specialized version.  This is done by
 * patching typenames and other aspects of the node according to a list of
 * template parameters
 * ----------------------------------------------------------------------------- */

static void cparse_template_expand(Node *templnode, Node *n, String *tname, String *rname, String *templateargs, List *patchlist, List *typelist,
                                   List *cpatchlist, Parm *unexpanded_variadic_parm, ParmList *expanded_variadic_parms) {
  static int expanded = 0;
  String *nodeType;
  if (!n)
    return;
  nodeType = nodeType(n);
  if (Getattr(n, "error")) {
    /* A redeclaration already reported as a conflict is not expanded, except for its constraint, so that when the
     * conflict is found again in the instantiation the two constraints are compared with the same template arguments. */
    Node *cs = Getattr(n, "constraint");
    if (cs)
      cparse_template_expand(templnode, cs, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
    return;
  }

  if (Equal(nodeType, "template")) {
    /* Change the node type back to normal */
    if (!expanded) {
      expanded = 1;
      set_nodeType(n, Getattr(n, "templatetype"));
      cparse_template_expand(templnode, n, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      expanded = 0;
      return;
    } else {
      /* Called when template appears inside another template */
      /* Member templates */

      /* The types and defaults of its template parameters, such as the default 'T' of 'template<class U, class V = T>' */
      add_parms(Getattr(n, "templateparms"), patchlist, typelist, 0);
      set_nodeType(n, Getattr(n, "templatetype"));
      cparse_template_expand(templnode, n, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      set_nodeType(n, "template");
      return;
    }
  } else if (Equal(nodeType, "cdecl")) {
    /* A simple C declaration */
    SwigType *t, *v, *d;
    String *code;
    t = Getattr(n, "type");
    v = Getattr(n, "value");
    d = Getattr(n, "decl");

    code = Getattr(n, "code");

    Append(typelist, t);
    Append(typelist, d);
    Append(patchlist, v);
    Append(cpatchlist, code);
    /* C++20 trailing requires-clause subtree (attribute "constraint" on the cdecl).  Recurse so the inner
       concept-id types and opaque expression text get the same T => int substitution as the cdecl's
       other patched fields. */
    {
      Node *cs = Getattr(n, "constraint");
      if (cs)
        cparse_template_expand(templnode, cs, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
    }

    if (Getattr(n, "conversion_operator")) {
      /* conversion operator "name" and "sym:name" attributes are unusual as they contain c++ types, so treat as code for patching */
      Append(cpatchlist, Getattr(n, "name"));
      if (Getattr(n, "sym:name")) {
        Append(cpatchlist, Getattr(n, "sym:name"));
      }
    }
    if (Strstr(Getattr(n, "storage"), "friend")) {
      String *symname = Getattr(n, "sym:name");
      if (symname) {
        String *stripped_name = SwigType_templateprefix(symname);
        Setattr(n, "sym:name", stripped_name);
        Delete(stripped_name);
      }
      Append(typelist, Getattr(n, "name"));
    }

    expand_parms(n, "parms", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    expand_parms(n, "throws", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);

  } else if (Equal(nodeType, "class")) {
    /* Patch base classes */
    {
      int b = 0;
      for (b = 0; b < 3; ++b) {
        List *bases = Getattr(n, baselists[b]);
        if (bases) {
          int i;
          int ilen = Len(bases);
          for (i = 0; i < ilen; i++) {
            String *name = Copy(Getitem(bases, i));
            if (SwigType_isvariadic(name)) {
              Parm *parm = NewParmWithoutFileLineInfo(name, 0);
              Node *temp_parm_node = NewHash();
              Setattr(temp_parm_node, "variadicbaseparms", parm);
              assert(i == ilen - 1);
              Delitem(bases, i);
              expand_variadic_parms(temp_parm_node, "variadicbaseparms", unexpanded_variadic_parm, expanded_variadic_parms);
              {
                Parm *vp = Getattr(temp_parm_node, "variadicbaseparms");
                while (vp) {
                  String *name = Copy(Getattr(vp, "type"));
                  Append(bases, name);
                  Append(typelist, name);
                  vp = nextSibling(vp);
                }
              }
              Delete(temp_parm_node);
            } else {
              Setitem(bases, i, name);
              Append(typelist, name);
            }
            Delete(name);
          }
        }
      }
    }
    /* C++20 prefix requires-clause subtree (attribute "constraint" on the class node, set by
       cpp_template_decl when the prefix requires-clause is on a class template head). */
    {
      Node *cs = Getattr(n, "constraint");
      if (cs)
        cparse_template_expand(templnode, cs, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
    }
    /* Patch children */
    {
      Node *cn = firstChild(n);
      while (cn) {
        /* Capture the next sibling before recursion so iteration survives a child that detaches
         * itself from the tree, such as an empty pack using-declaration. */
        Node *next = nextSibling(cn);
        cparse_template_expand(templnode, cn, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
        cn = next;
      }
    }
  } else if (Equal(nodeType, "classforward")) {
    /* Nothing to expand */
  } else if (Equal(nodeType, "constructor")) {
    if (!(Getattr(n, "templatetype"))) {
      String *symname = Getattr(n, "sym:name");
      String *name;
      if (symname) {
        String *stripped_name = SwigType_templateprefix(symname);
        if (Strstr(tname, stripped_name)) {
          Replaceid(symname, stripped_name, tname);
        }
        Delete(stripped_name);
      }
      name = Getattr(n, "sym:name");
      if (name) {
        if (strchr(Char(name), '<')) {
          Clear(name);
          Append(name, rname);
        } else {
          String *tmp = Copy(name);
          Replace(tmp, tname, rname, DOH_REPLACE_ANY);
          Clear(name);
          Append(name, tmp);
          Delete(tmp);
        }
      }
    }
    Append(cpatchlist, Getattr(n, "code"));
    Append(typelist, Getattr(n, "decl"));
    expand_parms(n, "parms", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    expand_parms(n, "throws", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    /* C++20 trailing requires-clause on the constructor. */
    {
      Node *cs = Getattr(n, "constraint");
      if (cs)
        cparse_template_expand(templnode, cs, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
    }
  } else if (Equal(nodeType, "destructor")) {
    /* We only need to patch the dtor of the template itself, not the destructors of any nested classes, so check that the parent of this node is the root
     * template node, with the special exception for %extend which adds its methods under an intermediate node. */
    Node *parent = parentNode(n);
    if (parent == templnode || (parentNode(parent) == templnode && Equal(nodeType(parent), "extend"))) {
      String *symname = Getattr(n, "sym:name");
      if (symname)
        Replace(symname, tname, rname, DOH_REPLACE_ANY);
      Append(cpatchlist, Getattr(n, "code"));
    }
  } else if (Equal(nodeType, "using")) {
    String *name = Getattr(n, "name");
    String *uname = Getattr(n, "uname");

    /* A pack using-declaration ("using Ts::operator()...;") is stored as a single node with the 'pack' flag set.
     * During %template instantiation each pack type must become a separate concrete using-declaration in the
     * parse tree, resulting in one using-declaration per template parameter in the pack passed to %template. */
    if (Getattr(n, "pack") && unexpanded_variadic_parm) {
      if (!expanded_variadic_parms) {
        /* Empty pack: the using-declaration introduces no names ([temp.variadic]), so detach the
         * placeholder node from the instantiated class.  */
        DohIncref(n); /* keep n alive for Delete */
        removeNode(n);
        Delete(n);
        return;
      } else {
        String *pack_name = Getattr(unexpanded_variadic_parm, "name"); /* e.g. "Ts" */
        String *orig_uname = Copy(uname);
        String *member_name = Copy(name);
        Node *parent = parentNode(n);
        Node *prev = n;
        Parm *ep = expanded_variadic_parms;

        /* Patch the existing node in place for the first concrete type. */
        String *new_uname = Copy(orig_uname);
        Replaceid(new_uname, pack_name, Getattr(ep, "type"));
        Setattr(n, "uname", new_uname);
        Setattr(n, "name", member_name);
        Setattr(n, "sym:needs_symtab", "1"); /* for later call to add_symbols() to add to symbol table */
        Delattr(n, "pack");
        Delete(new_uname);
        ep = nextSibling(ep);

        /* Insert one sibling for each remaining concrete type (second, third, ...) immediately after n.
         * The caller's child iteration captured nextSibling(n) before recursing into this node, so siblings
         * inserted here are neither skipped (when n was the last child) nor visited a second time.  Each
         * insertion is expanded in place so it gets the same template-parameter patching and symbol-table
         * registration via the fall-through below that the first concrete node receives. */
        while (ep) {
          Node *copy = copyNode(n);
          Node *after = nextSibling(prev);
          String *uc = Copy(orig_uname);
          Replaceid(uc, pack_name, Getattr(ep, "type"));
          Setattr(copy, "uname", uc);
          Setattr(copy, "name", Copy(member_name));
          Delete(uc);
          set_previousSibling(copy, prev);
          set_nextSibling(prev, copy);
          set_parentNode(copy, parent);
          if (after) {
            set_nextSibling(copy, after);
            set_previousSibling(after, copy);
          } else if (parent) {
            set_lastChild(parent, copy);
          }
          cparse_template_expand(
            templnode, copy, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
          prev = copy;
          ep = nextSibling(ep);
        }
        Delete(orig_uname);
        Delete(member_name);

        /* Refresh local variables after the in place patch, then fall through to normal handling. */
        name = Getattr(n, "name");
        uname = Getattr(n, "uname");
      }
    }

    if (uname) {
      /* Always add uname to the patchlist so template parameters are substituted, whether the qualifier is a template-id
       * (e.g. 'using BaseTemplate<T>::method;') or a bare type-template parameter used directly as the base
       * (e.g. 'using I::call;' inside 'template <typename I> struct Derived : I'). */
      Append(patchlist, uname);
    }
    if (!(Getattr(n, "templatetype"))) {
      /* Copied from handling "constructor" .. not sure if all this is needed */
      String *symname;
      String *stripped_name = SwigType_templateprefix(name);
      if (Strstr(tname, stripped_name)) {
        Replaceid(name, stripped_name, tname);
      }
      Delete(stripped_name);
      symname = Getattr(n, "sym:name");
      if (symname) {
        stripped_name = SwigType_templateprefix(symname);
        if (Strstr(tname, stripped_name)) {
          Replaceid(symname, stripped_name, tname);
        }
        Delete(stripped_name);
      }
      if (strchr(Char(name), '<')) {
        Append(patchlist, Getattr(n, "name"));
      }
      name = Getattr(n, "sym:name");
      if (name) {
        if (strchr(Char(name), '<')) {
          Clear(name);
          Append(name, rname);
        } else {
          String *tmp = Copy(name);
          Replace(tmp, tname, rname, DOH_REPLACE_ANY);
          Clear(name);
          Append(name, tmp);
          Delete(tmp);
        }
      }
    }

    if (Getattr(n, "namespace")) {
      /* Namespace link.   This is nasty.  Is other namespace defined? */
    }
  } else if (Equal(nodeType, "constraint")) {
    /* C++20 constraint subtree.  For atom nodes, queue the kind specific inner strings for substitution;
     * for and/or nodes, just recurse into the operand chain. */
    Node *cn;
    String *op = Getattr(n, "op");
    if (op && Equal(op, "atom")) {
      String *kind = Getattr(n, "kind");
      if (kind) {
        if (Equal(kind, "concept-id")) {
          /* The "type" attribute is a SwigType encoded concept-id that includes any '<args>' suffix, so
           * a single typelist entry covers both the concept's qualified name and its argument list. */
          Append(typelist, Getattr(n, "type"));
        } else if (Equal(kind, "expression")) {
          Append(cpatchlist, Getattr(n, "value"));
        }
        /* parens / requires-expression / fold: structure lives in firstChild, picked up by the recursion below. */
      }
    }
    cn = firstChild(n);
    while (cn) {
      cparse_template_expand(templnode, cn, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      cn = nextSibling(cn);
    }
  } else if (Equal(nodeType, "requires-expression")) {
    Node *cn;
    expand_parms(n, "parms", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    cn = firstChild(n);
    while (cn) {
      cparse_template_expand(templnode, cn, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      cn = nextSibling(cn);
    }
  } else if (Equal(nodeType, "requirement")) {
    Node *cn;
    String *kind = Getattr(n, "kind");
    if (kind && Equal(kind, "type")) {
      Append(typelist, Getattr(n, "type"));
    } else {
      /* simple, compound, nested: opaque expression text needs T => int
       * via plain text replacement. */
      Append(cpatchlist, Getattr(n, "value"));
    }
    cn = firstChild(n);
    while (cn) {
      cparse_template_expand(templnode, cn, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      cn = nextSibling(cn);
    }
  } else {
    /* Look for obvious parameters */
    Node *cn;
    Append(cpatchlist, Getattr(n, "code"));
    Append(typelist, Getattr(n, "type"));
    Append(typelist, Getattr(n, "decl"));
    expand_parms(n, "parms", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    /* Typemap attribute values are code strings like 'code' above, so substitute C++ type strings rather than SwigTypes. */
    expand_parms(n, "kwargs", unexpanded_variadic_parm, expanded_variadic_parms, Equal(nodeType, "typemap") ? cpatchlist : patchlist, typelist, 0);
    expand_parms(n, "pattern", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 1);
    expand_parms(n, "throws", unexpanded_variadic_parm, expanded_variadic_parms, patchlist, typelist, 0);
    cn = firstChild(n);
    while (cn) {
      cparse_template_expand(templnode, cn, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, expanded_variadic_parms);
      cn = nextSibling(cn);
    }
  }
}

/* -----------------------------------------------------------------------------
 * cparse_fix_function_decl()
 *
 * Move the prefix of the "type" attribute (excluding any trailing qualifier)
 * to the end of the "decl" attribute.
 * Examples:
 *   decl="f().", type="p.q(const).char"  => decl="f().p.", type="q(const).char"
 *   decl="f().p.", type="p.SomeClass"    => decl="f().p.p.", type="SomeClass"
 *   decl="f().", type="r.q(const).p.int" => decl="f().r.q(const).p.", type="int"
 * ----------------------------------------------------------------------------- */

static void cparse_fix_function_decl(String *name, SwigType *decl, SwigType *type) {
  String *prefix;
  int prefixLen;
  SwigType *last;

  /* The type's prefix is what potentially has to be moved to the end of 'decl' */
  prefix = SwigType_prefix(type);

  /* First some parts (qualifier and array) have to be removed from prefix
     in order to remain in the 'type' attribute. */
  last = SwigType_last(prefix);
  while (last) {
    if (SwigType_isqualifier(last) || SwigType_isarray(last)) {
      /* Keep this part in the 'type' */
      Delslice(prefix, Len(prefix) - Len(last), DOH_END);
      Delete(last);
      last = SwigType_last(prefix);
    } else {
      /* Done with processing prefix */
      Delete(last);
      last = 0;
    }
  }

  /* Transfer prefix from the 'type' to the 'decl' attribute */
  prefixLen = Len(prefix);
  if (prefixLen > 0) {
    Append(decl, prefix);
    Delslice(type, 0, prefixLen);
    if (template_debug) {
      Printf(stdout, "    change function '%s' to type='%s', decl='%s'\n", name, type, decl);
    }
  }

  Delete(prefix);
}

/* -----------------------------------------------------------------------------
 * cparse_postprocess_expanded_template()
 *
 * This function postprocesses the given node after template expansion.
 * Currently the only task to perform is fixing function decl and type attributes.
 * ----------------------------------------------------------------------------- */

static void cparse_postprocess_expanded_template(Node *n) {
  String *nodeType;
  if (!n)
    return;
  nodeType = nodeType(n);
  if (Getattr(n, "error"))
    return;

  if (Equal(nodeType, "cdecl")) {
    /* A simple C declaration */
    SwigType *d = Getattr(n, "decl");
    if (GetFlag(n, "autodependent") && Getattr(n, "type")) {
      /* An auto variable deduced as a type template parameter, such as from 'T()', deduces the argument without
       * its reference and top level cv-qualifiers. */
      SwigType_remove_qualifier_reference(Getattr(n, "type"));
    }
    if (d && SwigType_isfunction(d)) {
      /* A function node */
      SwigType *t = Getattr(n, "type");
      if (t) {
        String *name = Getattr(n, "name");
        cparse_fix_function_decl(name, d, t);
      }
    }
  } else {
    /* Look for any children */
    Node *cn = firstChild(n);
    while (cn) {
      cparse_postprocess_expanded_template(cn);
      cn = nextSibling(cn);
    }
  }
}

/* -----------------------------------------------------------------------------
 * replace_placeholder_decltype()
 *
 * Replace a 'decltype(name)' base of type 't', 'name' being a placeholder non-type template parameter, the 'N' of
 * 'template<auto N>', with 'argtype', its argument's type.  SwigType_typename_replace() handles any other decltype.
 * ----------------------------------------------------------------------------- */

static void replace_placeholder_decltype(SwigType *t, String *name, SwigType *argtype) {
  String *expr = SwigType_decltype_expr(t);
  if (expr && Equal(expr, name)) {
    SwigType *prefix = SwigType_prefix(t);
    Clear(t);
    Append(t, prefix);
    Append(t, argtype);
    Delete(prefix);
  }
  Delete(expr);
}

/* -----------------------------------------------------------------------------
 * splice_partial_slot()
 *
 * Bind a single $N substitution: at the given 0-based index in *templateparms_p,
 * replace the slot's type with bound_type for a non-variadic primary parm, or
 * splice bound_type (a parenthesised parmlist like "(int,double)" or "()") as
 * zero or more parms in place of the slot for a variadic primary parm. The
 * variadic-ness is read from templateparmsraw, which is the unmodified
 * partial-spec parm list captured before any binding took place.
 * ----------------------------------------------------------------------------- */

static void splice_partial_slot(int index, SwigType *bound_type, ParmList **templateparms_p, ParmList *templateparmsraw) {
  ParmList *templateparms = *templateparms_p;
  Parm *parm = ParmList_nth_parm(templateparms, index);
  if (!parm)
    return;
  Parm *raw_parm = ParmList_nth_parm(templateparmsraw, index);
  int parm_is_variadic = raw_parm && SwigType_isvariadic(Getattr(raw_parm, "type"));
  if (parm_is_variadic) {
    List *types = SwigType_parmlist(bound_type);
    ParmList *new_parms = 0;
    Parm *last_new_parm = 0;
    int i, nargs = Len(types);
    for (i = 0; i < nargs; i++) {
      SwigType *argtype = Copy((SwigType *)Getitem(types, i));
      Parm *new_parm = NewParmWithoutFileLineInfo(argtype, 0);
      if (!new_parms) {
        new_parms = new_parm;
      } else {
        set_nextSibling(last_new_parm, new_parm);
      }
      last_new_parm = new_parm;
    }
    new_parms = ParmList_join(new_parms, nextSibling(parm));
    if (index == 0) {
      *templateparms_p = new_parms;
    } else {
      Parm *prev = ParmList_nth_parm(templateparms, index - 1);
      assert(prev);
      set_nextSibling(prev, new_parms);
    }
    Delete(types);
  } else {
    Setattr(parm, "type", bound_type);
  }
}

/* -----------------------------------------------------------------------------
 * bind_partial_leaf()
 *
 * Bind a leaf substitution: partialtype contains exactly one $N, optionally
 * decorated with prefix elements (eg "p.$1", "r.q(const).$1") and/or a leading
 * "v." marker for a variadic capture. The bound concrete type is extracted
 * from `concrete` by matching the prefix and suffix around $N; for a variadic
 * capture, the extracted text is wrapped as a parenthesised parmlist before
 * being installed via splice_partial_slot. templateparmsraw is the unmodified
 * partial-spec parm list, used to identify which $N slots are variadic.
 *
 * Example (decorated leaf):
 *   template <typename T> struct Foo<T *const&> {};   // partial = r.q(const).p.$1
 *   %template(FooIPCR) Foo<int *const&>;              // concrete = r.q(const).p.int
 * partialtype       = r.q(const).p.$1
 * concrete          = r.q(const).p.int
 * templateparmsraw  = (typename T)                    /-- $1 is non-variadic --/
 *   prefix "r.q(const).p." and empty suffix strip to leave "int"
 *   $1 matches to int
 *
 * Example (variadic capture):
 *   template <typename...> struct Pack {};
 *   template <typename... R> struct Foo<Pack<R...>> {};   // inner partial = Pack<(v.$1)>
 *   %template(FooPackID) Foo<Pack<int, double>>;          // inner concrete = Pack<(int,double)>
 * partialtype       = Pack<(v.$1)>
 * concrete          = Pack<(int,double)>
 * templateparmsraw  = (typename... R)                     /-- $1 is variadic --/
 *   prefix "Pack<(" (with the trailing "v." stripped) and suffix ")>" enclose "int,double"
 *   v.$1 captures the pack and matches to (int,double)
 * ----------------------------------------------------------------------------- */

static void bind_partial_leaf(SwigType *concrete, SwigType *partialtype, ParmList **templateparms_p, ParmList *templateparmsraw) {
  const char *cp = Char(partialtype);
  const char *c = strchr(cp, '$');
  assert(c);

  int prefix_length = (int)(c - cp);
  int type_length = Len(concrete);
  const char *suffix = c + 1;
  while (isdigit((int)*suffix))
    suffix++;
  int suffix_length = (int)strlen(suffix);
  int index = atoi(c + 1) - 1;
  assert(index >= 0);

  /* Skip a trailing 2-character variadic marker "v." in the prefix - it is not present in the concrete type. */
  int is_variadic_capture = (prefix_length >= 2 && Strncmp(cp + prefix_length - 2, "v.", 2) == 0);
  int real_prefix_length = is_variadic_capture ? prefix_length - 2 : prefix_length;
  String *real_prefix = NewStringWithSize(cp, real_prefix_length);
  SwigType *bound;
  if (Strstr(concrete, real_prefix) == Char(concrete) && strcmp(Char(concrete) + type_length - suffix_length, suffix) == 0) {
    bound = NewStringWithSize(Char(concrete) + real_prefix_length, type_length - suffix_length - real_prefix_length);
    if (is_variadic_capture) {
      /* Wrap the captured pack as a proper parmlist for splice_partial_slot. */
      SwigType *parmlist = NewStringf("(%s)", bound);
      Delete(bound);
      bound = parmlist;
    }
  } else {
    /* Pattern doesn't match - fallback to using the full type. */
    bound = Copy(concrete);
  }
  Delete(real_prefix);

  splice_partial_slot(index, bound, templateparms_p, templateparmsraw);
  Delete(bound);
}

/* Forward declaration for recursion. */
static void resolve_partial_args(SwigType *concrete, SwigType *partialtype, ParmList **templateparms_p, ParmList *templateparmsraw);

/* -----------------------------------------------------------------------------
 * resolve_partial_arglists()
 *
 * Pair pp_inner (partial-spec arg list, may contain $N) against c_inner
 * (concrete arg list) elementwise and bind each $N. A trailing variadic v.$N
 * in pp_inner absorbs all remaining concrete items as a parenthesised
 * parmlist for splice_partial_slot. templateparmsraw is the unmodified
 * partial-spec parm list, used to identify which $N slots are variadic.
 *
 * Example:
 *   template <typename A, typename... ARGS> struct Foo<Pack<A, ARGS...>> {};
 *   %template(FooID) Foo<Pack<int, double, float>>;
 * pp_inner          = ($1,v.$2)
 * c_inner           = (int,double,float)
 * templateparmsraw  = (typename A, typename... ARGS)  /-- $2 is variadic --/
 *   $1   matches to int
 *   v.$2 matches to the remaining args as (double,float)
 * ----------------------------------------------------------------------------- */

static void resolve_partial_arglists(List *c_inner, List *pp_inner, ParmList **templateparms_p, ParmList *templateparmsraw) {
  int n_pp = Len(pp_inner);
  int n_c = Len(c_inner);
  int i;
  for (i = 0; i < n_pp; i++) {
    SwigType *pp = (SwigType *)Getitem(pp_inner, i);
    if (i == n_pp - 1 && SwigType_isvariadic(pp)) {
      /* Trailing variadic captures all remaining concrete items as a parmlist. */
      String *parmlist = NewString("(");
      int j;
      for (j = i; j < n_c; j++) {
        if (j > i)
          Append(parmlist, ",");
        Append(parmlist, (SwigType *)Getitem(c_inner, j));
      }
      Append(parmlist, ")");
      const char *pps = Char(pp);
      assert(strncmp(pps, "v.$", 3) == 0);
      int index = atoi(pps + 3) - 1;
      splice_partial_slot(index, parmlist, templateparms_p, templateparmsraw);
      Delete(parmlist);
    } else if (i < n_c) {
      SwigType *c = (SwigType *)Getitem(c_inner, i);
      resolve_partial_args(c, pp, templateparms_p, templateparmsraw);
    }
  }
}

/* -----------------------------------------------------------------------------
 * resolve_partial_args()
 *
 * Walk partialtype against concrete, pairing each $N substitution with the
 * corresponding sub-component of concrete and binding it into *templateparms_p.
 *
 * partialtype: type from a partial specialization where template parameter
 *   names have been replaced by $N variables, eg "Pack<($1,v.$2)>".
 * concrete:    matching instantiated type, eg "Pack<(int,double)>".
 * templateparmsraw: unmodified partial-spec parm list, used only to decide
 *   whether each $N slot is variadic.
 *
 * If partialtype has at most one $ substitution, it is bound as a leaf via
 * prefix/suffix extraction (handles decorated leaves like p.$1, r.q(const).$1).
 *
 * If partialtype has multiple $ substitutions, it is structurally decomposed:
 *   - template wrapper Foo<(...)> via SwigType_templateargslist,
 *   - function type f(args).result via SwigType_pop_function (return type
 *     resolved separately, args resolved as a parmlist).
 * The inner partial list is paired pairwise with the inner concrete list and
 * resolved recursively. A trailing variadic v.$N in the inner partial list
 * absorbs any remaining concrete inner items as a parenthesised parmlist.
 * ----------------------------------------------------------------------------- */

static void resolve_partial_args(SwigType *concrete, SwigType *partialtype, ParmList **templateparms_p, ParmList *templateparmsraw) {
  int dollars = 0;
  const char *s;
  for (s = Char(partialtype); *s; s++) {
    if (*s == '$')
      dollars++;
  }
  if (dollars == 0)
    return;
  if (dollars == 1) {
    bind_partial_leaf(concrete, partialtype, templateparms_p, templateparmsraw);
    return;
  }

  /* Multiple substitutions: function type f(args).result */
  if (SwigType_isfunction(partialtype) && SwigType_isfunction(concrete)) {
    SwigType *pp_copy = Copy(partialtype);
    SwigType *c_copy = Copy(concrete);
    SwigType *pp_fpart = SwigType_pop_function(pp_copy); /* leaves return type in pp_copy */
    SwigType *c_fpart = SwigType_pop_function(c_copy);
    /* Resolve return type (pp_copy may itself contain $N substitutions). */
    resolve_partial_args(c_copy, pp_copy, templateparms_p, templateparmsraw);
    /* Resolve function args. */
    List *pp_args = SwigType_parmlist(pp_fpart);
    List *c_args = SwigType_parmlist(c_fpart);
    if (pp_args && c_args)
      resolve_partial_arglists(c_args, pp_args, templateparms_p, templateparmsraw);
    Delete(pp_args);
    Delete(c_args);
    Delete(pp_fpart);
    Delete(c_fpart);
    Delete(pp_copy);
    Delete(c_copy);
    return;
  }

  /* Multiple substitutions: structurally decompose the template wrapper. */
  List *pp_inner = SwigType_templateargslist(partialtype);
  List *c_inner = SwigType_templateargslist(concrete);
  if (pp_inner && c_inner)
    resolve_partial_arglists(c_inner, pp_inner, templateparms_p, templateparmsraw);
  Delete(pp_inner);
  Delete(c_inner);
}

/* -----------------------------------------------------------------------------
 * rebuild_abbreviated_decl()
 *
 * Rebuild an abbreviated function template's declarator parameters from its parms, which have the invented template
 * parameters to substitute: 'f(auto).' becomes 'f(__dummy_auto_0__).' and expands to 'f(int).'.  Only the node being
 * instantiated is rebuilt, as a directive's declarator spelt with 'auto' matches the template's declarator as written.
 * ----------------------------------------------------------------------------- */

static void rebuild_abbreviated_decl(Node *n) {
  ParmList *parms = Getattr(n, "parms");
  SwigType *decl = Getattr(n, "decl");
  Parm *tp;
  int abbreviated = 0;
  for (tp = Getattr(n, "templateparms"); tp && !abbreviated; tp = nextSibling(tp))
    abbreviated = GetFlag(tp, "abbreviated_auto");
  if (abbreviated && parms && SwigType_isfunction(decl)) {
    SwigType *newdecl = SwigType_replace_function_parms(Copy(decl), parms);
    Setattr(n, "decl", newdecl);
    Delete(newdecl);
  }
}

/* -----------------------------------------------------------------------------
 * explicit_template_argument_count()
 *
 * The number of an instantiation's template arguments that make up its name, which directives match, and the generated
 * call: those a call can write, so none after the first pack, which takes every explicit argument left.  An abbreviated
 * template's invented parameters are written although deducible, so the call reaches the one instantiated, 'f<const int>'.
 * ----------------------------------------------------------------------------- */

static int explicit_template_argument_count(ParmList *templateparms, ParmList *tparms) {
  Parm *pack = ParmList_find_variadic_parm(templateparms, 0);
  int later_singles = pack ? ParmList_len_nonvariadic(nextSibling(pack)) : 0;
  return ParmList_len(tparms) - later_singles;
}

/* -----------------------------------------------------------------------------
 * template_parm_placeholder()
 *
 * A name for the template parameter at 'position' that cannot occur in a type or in code, which replaces the
 * parameter's name until every parameter's name is replaced, before the template arguments replace the placeholders.
 * ----------------------------------------------------------------------------- */

static String *template_parm_placeholder(int position) {
  return NewStringf("$swig_tparm%d", position);
}

/* -----------------------------------------------------------------------------
 * template_pack_placeholders()
 *
 * A copy of 'expanded_variadic_parms', the template arguments of a variadic template parameter pack, with a
 * placeholder as the type of each, which replaces the argument when the pack is expanded until every template
 * parameter's name is replaced.  0 if there are no arguments.
 * ----------------------------------------------------------------------------- */

static ParmList *template_pack_placeholders(ParmList *expanded_variadic_parms) {
  ParmList *placeholders = CopyParmList(expanded_variadic_parms);
  Parm *p;
  int position = 1;
  for (p = placeholders; p; p = nextSibling(p), position++) {
    String *placeholder = NewStringf("$swig_tpack%d", position);
    Setattr(p, "type", placeholder);
    Delete(placeholder);
  }
  return placeholders;
}

/* -----------------------------------------------------------------------------
 * Swig_cparse_template_expand()
 * ----------------------------------------------------------------------------- */

int Swig_cparse_template_expand(Node *n, String *rname, ParmList *tparms, Symtab *tscope) {
  List *patchlist, *cpatchlist, *typelist;
  String *templateargs;
  String *tname;
  String *name_with_templateargs = 0;
  String *tbase;
  Parm *unexpanded_variadic_parm = 0;
  ParmList *expanded_variadic_parms = 0;
  ParmList *pack_placeholders;
  ParmList *templateparms = Getattr(n, "templateparms");
  ParmList *templateparmsraw = 0;
  patchlist = NewList();  /* List of String * ("name" and "value" attributes) */
  cpatchlist = NewList(); /* List of String * (code) */
  typelist = NewList();   /* List of SwigType * types */

  rebuild_abbreviated_decl(n);

  templateargs = NewStringEmpty();
  if (Equal(Getattr(n, "templatetype"), "cdecl") && SwigType_isfunction(Getattr(n, "decl"))) {
    ParmList *emit_parms = CopyParmListMax(tparms, explicit_template_argument_count(templateparms, tparms));
    SwigType_add_template(templateargs, emit_parms);
    Delete(emit_parms);
  } else {
    SwigType_add_template(templateargs, tparms);
  }

  tname = Copy(Getattr(n, "name"));
  tbase = Swig_scopename_last(tname);

  if (Getattr(n, "partialargs")) {
    /* Partial specialization */
    ParmList *templateparmsraw = CopyParmList(Getattr(n, "templateparms"));
    Setattr(n, "templateparmsraw", templateparmsraw);
    templateparms = CopyParmList(Getattr(n, "templateparms"));
    Parm *p, *tp;
    ParmList *ptargs = SwigType_function_parms(Getattr(n, "partialargs"), n);
    p = ptargs;
    tp = tparms;
    /* Adjust templateparms so that the type is expanded, eg typename => int */
    while (p) {
      SwigType *ptype = Getattr(p, "type");
      SwigType *tptype = tp ? Getattr(tp, "type") : 0;
      if (ptype && (tptype || SwigType_isvariadic(ptype))) {
        SwigType *ty = tptype ? Swig_symbol_typedef_reduce(tptype, tscope) : NewStringEmpty();
        resolve_partial_args(ty, ptype, &templateparms, templateparmsraw);
        Delete(ty);
      }
      p = nextSibling(p);
      if (tp)
        tp = nextSibling(tp);
    }
    Delete(ptargs);
    Setattr(n, "templateparms", templateparms);
  } else {
    Setattr(n, "templateparmsraw", Getattr(n, "templateparms"));
    templateparms = CopyParmList(tparms);
    Setattr(n, "templateparms", templateparms);
  }

  /* Handle variadic parms.  The variadic may sit anywhere in the templateparms list -
   * C++20 [dcl.fct]/19 appends invented type template parameters (from abbreviated
   * 'auto' parms) after the explicit list, which can leave the pack in the middle.
   * Slice out exactly the user args the pack absorbs so downstream consumers
   * (expand_variadic_parms, SwigType_variadic_replace) iterate to NULL without
   * accidentally walking into trailing invented entries. */
  templateparmsraw = Getattr(n, "templateparmsraw");
  {
    int variadic_pos = 0;
    unexpanded_variadic_parm = ParmList_find_variadic_parm(templateparmsraw, &variadic_pos);
    if (unexpanded_variadic_parm) {
      /* Explicit arguments fill the first pack ([temp.arg.explicit]/9) and leave later packs empty, so the first takes all
       * but those of the non-pack parms, counted as such so that a second pack comes out empty, not one argument short. */
      int absorbed = ParmList_len(templateparms) - ParmList_len_nonvariadic(templateparmsraw);
      Parm *slice = ParmList_nth_parm(templateparms, variadic_pos);
      expanded_variadic_parms = CopyParmListMax(slice, absorbed);
    }
  }

  /* A variadic template parameter pack is expanded with placeholders for its arguments, which replace them only after
   * every template parameter's name is replaced, so that a name in them is not replaced too, such as the 'T' given for
   * 'Ts' here:
   *   template<class T, class... Ts> struct V { void f(T t, Ts... ts); };
   *   %template(VT) V<int, T>;
   */
  pack_placeholders = template_pack_placeholders(expanded_variadic_parms);

  /*  Printf(stdout,"targs = '%s'\n", templateargs);
     Printf(stdout,"rname = '%s'\n", rname);
     Printf(stdout,"tname = '%s'\n", tname);  */
  cparse_template_expand(n, n, tname, rname, templateargs, patchlist, typelist, cpatchlist, unexpanded_variadic_parm, pack_placeholders);

  /* Set the name */
  {
    String *name = Getattr(n, "name");
    if (name) {
      String *nodeType = nodeType(n);
      name_with_templateargs = NewStringf("%s%s", name, templateargs);
      if (!(Equal(nodeType, "constructor") || Equal(nodeType, "destructor"))) {
        Setattr(n, "name", name_with_templateargs);
      }
    }
  }

  /* Patch all of the types */
  {
    Parm *tp = Getattr(n, "templateparms");
    /*    Printf(stdout,"%s\n", ParmList_str_defaultargs(tp)); */

    if (tp) {
      Symtab *tsdecl = Getattr(n, "sym:symtab");
      String *tsname = Getattr(n, "sym:name");
      /* The types in typelist in which a template parameter is replaced, so that the template's own name is too */
      List *patched_types = NewList();
      Iterator ti;
      int named = 0;
      int position;
      int i;
      Parm *p;

      /* Replace each template parameter's name with a placeholder first and then each placeholder with its template
       * argument, so that a name in an argument is not replaced by a later parameter's argument, such as the 'U' given
       * for 'T' here:
       *   template<class T, class U> struct Y { T t; };
       *   %template(YU) Y<U, int>;
       */
      for (p = tp, position = 1; p; p = nextSibling(p), position++) {
        String *name = Getattr(p, "name");
        if (name) {
          String *placeholder = template_parm_placeholder(position);
          named = 1;

          for (i = 0; i < Len(patchlist); i++) {
            /* Patch String or SwigType, eg the T in Foo<(T)> or the TT in X<(TT)>::meth */
            Replace(Getitem(patchlist, i), name, placeholder, DOH_REPLACE_ID);
          }

          for (i = 0; i < Len(cpatchlist); i++) {
            /* Patch String with C++ String type, eg the T in Foo< T > or the TT in X< TT >::meth, also #T */
            Replace(Getitem(cpatchlist, i), name, placeholder, DOH_REPLACE_ID);
          }
          Delete(placeholder);
        }
      }

      for (i = 0; i < Len(typelist); i++) {
        SwigType *s = Getitem(typelist, i);
        int patched = 0;

        if (named)
          SwigType_variadic_replace(s, unexpanded_variadic_parm, pack_placeholders);

        for (p = tp, position = 1; p; p = nextSibling(p), position++) {
          String *name = Getattr(p, "name");
          SwigType *argtype = Getattr(p, "argtype");
          if (name) {
            Node *tynode;
            String *tyname;

            if (argtype)
              replace_placeholder_decltype(s, name, argtype);

            /*
              The approach of 'trivially' replacing template arguments is kind of fragile.
              In particular if types with similar name in different namespaces appear.
              We will not replace template args if a type/class exists with the same
              name which is not a template.
            */
            tynode = Swig_symbol_clookup(s, 0);
            tyname = tynode ? Getattr(tynode, "sym:name") : 0;
            if (!tyname || !tsname || !Equal(tyname, tsname) || Getattr(tynode, "templatetype")) {
              String *placeholder = template_parm_placeholder(position);
              SwigType_typename_replace(s, name, placeholder);
              Delete(placeholder);
              patched = 1;
            }
          }
        }
        if (patched)
          Append(patched_types, s);
      }

      /* The arguments of a variadic template parameter pack replace their placeholders */
      {
        Parm *ep;
        Parm *pp;
        for (ep = expanded_variadic_parms, pp = pack_placeholders; ep && pp; ep = nextSibling(ep), pp = nextSibling(pp)) {
          SwigType *argtype = Getattr(ep, "type");
          String *pack_placeholder = Getattr(pp, "type");
          String *argstr = SwigType_str(argtype, 0);
          for (i = 0; i < Len(patchlist); i++) {
            Replace(Getitem(patchlist, i), pack_placeholder, argtype, DOH_REPLACE_ID);
          }
          for (i = 0; i < Len(typelist); i++) {
            SwigType_typename_replace(Getitem(typelist, i), pack_placeholder, argtype);
          }
          for (i = 0; i < Len(cpatchlist); i++) {
            Replace(Getitem(cpatchlist, i), pack_placeholder, argstr, DOH_REPLACE_ID);
          }
          Delete(argstr);
        }
      }

      for (p = tp, position = 1; p; p = nextSibling(p), position++) {
        String *name = Getattr(p, "name");
        if (name) {
          String *value = Getattr(p, "value");
          String *placeholder = template_parm_placeholder(position);
          String *stringised = NewStringf("#%s", placeholder);
          String *qvalue;
          String *dvalue;
          String *valuestr;
          String *quoted;

          if (!value)
            value = Getattr(p, "type");
          qvalue = Swig_symbol_typedef_reduce(value, tsdecl);
          dvalue = Swig_symbol_type_qualify(qvalue, tsdecl);
          if (SwigType_istemplate(dvalue)) {
            String *ty = Swig_symbol_template_deftype(dvalue, tscope);
            Delete(dvalue);
            dvalue = ty;
          }

          assert(dvalue);
          valuestr = SwigType_str(dvalue, 0);
          quoted = NewStringf("\"%s\"", valuestr);

          for (i = 0; i < Len(patchlist); i++) {
            Replace(Getitem(patchlist, i), placeholder, dvalue, DOH_REPLACE_ID);
          }
          for (i = 0; i < Len(typelist); i++) {
            SwigType_typename_replace(Getitem(typelist, i), placeholder, dvalue);
          }
          for (i = 0; i < Len(cpatchlist); i++) {
            String *s = Getitem(cpatchlist, i);
            /* Stringising that ought to be done in the preprocessor really, eg #T => "int" */
            Replace(s, stringised, quoted, DOH_REPLACE_ID);
            Replace(s, placeholder, valuestr, DOH_REPLACE_ID);
          }
          Delete(quoted);
          Delete(valuestr);
          Delete(dvalue);
          Delete(qvalue);
          Delete(stringised);
          Delete(placeholder);
        }
      }

      /* The template's own name is replaced last, so that the template arguments it is given are not replaced */
      if (named) {
        for (i = 0; i < Len(patchlist); i++) {
          /* Try treat the string as a proper SwigType thought it's usually a string containing an unparsed
           * C type.  The proper fix would be to parse the String to convert it to a SwigType say using
           * Swig_cparse_type, but we'd need a re-entrant parser for that. This hack usually works for simple types.
           */
          SwigType_typename_replace(Getitem(patchlist, i), tbase, name_with_templateargs);
        }
      }
      for (ti = First(patched_types); ti.item; ti = Next(ti)) {
        SwigType_typename_replace(ti.item, tbase, name_with_templateargs);
      }
      Delete(patched_types);
    } else {
      /* No template parameters at all.  This could be a specialization */
      int i, sz;
      sz = Len(typelist);
      for (i = 0; i < sz; i++) {
        String *s = Getitem(typelist, i);
        SwigType_variadic_replace(s, unexpanded_variadic_parm, expanded_variadic_parms);
        SwigType_typename_replace(s, tbase, name_with_templateargs);
      }
    }
  }
  cparse_postprocess_expanded_template(n);

  /* Patch bases */
  {
    List *bases = Getattr(n, "baselist");
    if (bases) {
      Iterator b;
      for (b = First(bases); b.item; b = Next(b)) {
        String *qn = Swig_symbol_type_qualify(b.item, tscope);
        Clear(b.item);
        Append(b.item, qn);
        Delete(qn);
      }
    }
  }
  Delete(name_with_templateargs);
  Delete(patchlist);
  Delete(cpatchlist);
  Delete(typelist);
  Delete(tbase);
  Delete(tname);
  Delete(templateargs);
  Delete(pack_placeholders);
  Delete(expanded_variadic_parms);

  return 0;
}

typedef enum { ExactNoMatch = -2, PartiallySpecializedNoMatch = -1, PartiallySpecializedMatch = 1, ExactMatch = 2 } EMatch;

/* Forward declaration so the parmlist matcher and does_parm_match can call each other. */
static EMatch does_parm_match(SwigType *type, SwigType *partial_parm_type, Symtab *tscope, int *specialization_priority);

/* -----------------------------------------------------------------------------
 * is_exact_partial_type()
 *
 * Return 1 if parm matches $1, $2, $3 etc exactly without any other prefixes or
 * suffixes. Return 0 otherwise.
 * ----------------------------------------------------------------------------- */

static int is_exact_partial_type(const SwigType *type) {
  const char *c = Char(type);
  int is_exact = 0;
  if (*c == '$' && isdigit((int)*(c + 1))) {
    const char *suffix = c + 1;
    while (++suffix) {
      if (!isdigit((int)*suffix))
        break;
    }
    is_exact = (*suffix == 0);
  }
  return is_exact;
}

/* -----------------------------------------------------------------------------
 * match_partial_parmlists()
 *
 * Pair `parms` (concrete arg list) against `pp_parms` (partial-spec arg list,
 * may contain $N) elementwise. A trailing variadic v.$N in pp_parms absorbs
 * any trailing concrete entries.
 *
 * Returns 1 on full match with the summed sub-priorities written to *priority,
 * 0 on no match (priority left untouched).
 *
 * Example:
 *   template <typename A, typename... ARGS> struct Foo<Pack<A, ARGS...>> {};
 *   %template(FooID) Foo<Pack<int, double, float>>;
 * pp_parms = ($1,v.$2)
 * parms    = (int,double,float)
 *   $1   matches int     (one sub_priority)
 *   v.$2 matches double  (one sub_priority)
 *   v.$2 matches float   (one sub_priority)
 *   -> returns 1, *priority = sum of sub-priorities
 * ----------------------------------------------------------------------------- */

static int match_partial_parmlists(List *parms, List *pp_parms, Symtab *tscope, int *priority) {
  int parms_len = Len(parms);
  int pp_parms_len = Len(pp_parms);
  int has_variadic = 0;
  int sum = 0;
  int i;

  if (parms_len == 0 && pp_parms_len == 0) {
    *priority = 0;
    return 1;
  }
  if (pp_parms_len > 0) {
    SwigType *last_pp = (SwigType *)Getitem(pp_parms, pp_parms_len - 1);
    if (last_pp && SwigType_isvariadic(last_pp))
      has_variadic = 1;
  }

  if (has_variadic) {
    int required_parms = pp_parms_len - 1;
    SwigType *variadic_type;
    if (parms_len < required_parms)
      return 0;
    for (i = 0; i < required_parms; i++) {
      SwigType *p = (SwigType *)Getitem(parms, i);
      SwigType *pp = (SwigType *)Getitem(pp_parms, i);
      int sub_priority;
      EMatch m;
      if (!p || !pp)
        return 0;
      m = does_parm_match(p, pp, tscope, &sub_priority);
      if (m < (int)PartiallySpecializedMatch)
        return 0;
      sum += sub_priority;
    }
    variadic_type = (SwigType *)Getitem(pp_parms, required_parms);
    if (template_debug && parms_len > required_parms)
      Printf(stdout, "        variadic_type='%s'\n", variadic_type);
    for (i = required_parms; i < parms_len; i++) {
      SwigType *p = (SwigType *)Getitem(parms, i);
      int sub_priority;
      EMatch m;
      if (!p)
        return 0;
      if (template_debug)
        Printf(stdout, "        matching param[%d]='%s' against variadic='%s'\n", i, p, variadic_type);
      m = does_parm_match(p, variadic_type, tscope, &sub_priority);
      if (m < (int)PartiallySpecializedMatch)
        return 0;
      sum += sub_priority;
    }
    *priority = sum;
    return 1;
  }

  if (parms_len != pp_parms_len)
    return 0;
  for (i = 0; i < parms_len; i++) {
    SwigType *p = (SwigType *)Getitem(parms, i);
    SwigType *pp = (SwigType *)Getitem(pp_parms, i);
    int sub_priority;
    EMatch m;
    if (!p || !pp)
      return 0;
    m = does_parm_match(p, pp, tscope, &sub_priority);
    if (m < (int)PartiallySpecializedMatch)
      return 0;
    sum += sub_priority;
  }
  *priority = sum;
  return 1;
}

/* -----------------------------------------------------------------------------
 * does_parm_match()
 *
 * Template argument deduction - check if a template type matches a partially specialized
 * template parameter type. Typedef reduce 'partial_parm_type' to see if it matches 'type'.
 *
 * type - template parameter type to match against
 * partial_parm_type - specialized template type, for example, r.$1 (partially specialized) or r.int (fully specialized)
 * tscope - template scope
 * specialization_priority - (output) contains a value indicating how good the match is
 *   (higher is better) only set if return is set to PartiallySpecializedMatch or ExactMatch.
 * ----------------------------------------------------------------------------- */

static EMatch does_parm_match(SwigType *type, SwigType *partial_parm_type, Symtab *tscope, int *specialization_priority) {
  static const int EXACT_MATCH_PRIORITY = 99999; /* a number bigger than the length of any conceivable type */
  static const int TEMPLATE_MATCH_PRIORITY =
    1000; /* a priority added for each nested template, assumes max length of any prefix, such as r.q(const). , is less than this number */
  if (!type || !partial_parm_type) {
    *specialization_priority = -1;
    return PartiallySpecializedNoMatch;
  }
  SwigType *ty = Swig_symbol_typedef_reduce(type, tscope);
  SwigType *pp_prefix = SwigType_prefix(partial_parm_type);
  int pp_len = Len(pp_prefix);
  EMatch match = Strchr(partial_parm_type, '$') == 0 ? ExactNoMatch : PartiallySpecializedNoMatch;
  *specialization_priority = -1;

  if (Equal(ty, partial_parm_type)) {
    match = ExactMatch;
    *specialization_priority = EXACT_MATCH_PRIORITY; /* exact matches always take precedence */
  } else if (match == PartiallySpecializedNoMatch) {
    if ((pp_len > 0 && Strncmp(ty, pp_prefix, pp_len) == 0)) {
      /*
         Type starts with pp_prefix, so it is a partial specialization type match, for example,
         all of the following could match the type in the %template:
           template <typename T> struct XX {};
           template <typename T> struct XX<T &> {};         // r.$1
           template <typename T> struct XX<T const&> {};    // r.q(const).$1
           template <typename T> struct XX<T *const&> {};   // r.q(const).p.$1
           %template(XXX) XX<int *const&>;                  // r.q(const).p.int
         where type="r.q(const).p.int" will match either of pp_prefix="r.", pp_prefix="r.q(const)." pp_prefix="r.q(const).p."
      */
      match = PartiallySpecializedMatch;
      *specialization_priority = pp_len;
    } else if (pp_len == 0 && is_exact_partial_type(partial_parm_type)) {
      /*
         Type without a prefix match, as in $1 for int
           template <typename T, typename U> struct XX {};
           template <typename T, typename U> struct XX<T, U &> {};  // $1,r.$2
           %template(XXX) XX<int, double&>;                         // int,r.double
       */
      match = PartiallySpecializedMatch;
      *specialization_priority = pp_len;
    } else if (SwigType_isvariadic(partial_parm_type)) {
      /*
         Variadic partial parameter matches any concrete parameter type,
         e.g. matching int or double against v.$1.
       */
      if (template_debug) {
        Printf(stdout, "      variadic partial parameter match for type='%s' partial='%s'\n", type, partial_parm_type);
      }
      match = PartiallySpecializedMatch;
      *specialization_priority = pp_len;
    } else if (SwigType_isfunction(partial_parm_type) && SwigType_isfunction(ty)) {
      /*
        Function type partial specialization, eg:
          template <typename T> struct Func {};
          template <typename R, typename... A> struct Func<R(A...)> {};
          %template(FII) Func<int(int,int)>;
        matches type="f(int,int).int" and partial_parm_type="f(v.$2).$1"
      */
      SwigType *pp_copy = Copy(partial_parm_type);
      SwigType *t_copy = Copy(ty);
      SwigType *pp_fpart = SwigType_pop_function(pp_copy); /* leaves return type in pp_copy */
      SwigType *t_fpart = SwigType_pop_function(t_copy);
      List *pp_args = SwigType_parmlist(pp_fpart);
      List *t_args = SwigType_parmlist(t_fpart);
      int args_priority = 0;
      if (template_debug)
        Printf(stdout, "        function args='%s' pp_args='%s'\n", t_fpart, pp_fpart);
      if (match_partial_parmlists(t_args, pp_args, tscope, &args_priority)) {
        int ret_priority;
        EMatch ret_match = does_parm_match(t_copy, pp_copy, tscope, &ret_priority);
        if (ret_match >= (int)PartiallySpecializedMatch) {
          match = PartiallySpecializedMatch;
          *specialization_priority = args_priority + ret_priority + TEMPLATE_MATCH_PRIORITY;
        }
      }
      Delete(t_args);
      Delete(pp_args);
      Delete(t_fpart);
      Delete(pp_fpart);
      Delete(t_copy);
      Delete(pp_copy);
    } else {
      /*
        Check for template types that are templates such as
          template<typename V> struct Vect {};
          template<typename T> class XX {};
          template<class TT> class XX<Vect<TT>> {};
          %template(XXVectInt) XX<Vect<int>>;
        matches type="Vect<(int)>" and partial_parm_type="Vect<($1)>"
       */
      if (SwigType_istemplate(partial_parm_type) && SwigType_istemplate(ty)) {

        SwigType *qt = Swig_symbol_typedef_reduce(ty, tscope);
        String *tsuffix = SwigType_templatesuffix(qt);

        SwigType *pp_qt = Swig_symbol_typedef_reduce(partial_parm_type, tscope);
        String *pp_tsuffix = SwigType_templatesuffix(pp_qt);

        if (Equal(tsuffix, pp_tsuffix) && Len(tsuffix) == 0) {
          String *tprefix = SwigType_templateprefix(qt);
          String *qprefix = SwigType_typedef_qualified(tprefix);

          String *pp_tprefix = SwigType_templateprefix(pp_qt);
          String *pp_qprefix = SwigType_typedef_qualified(pp_tprefix);

          if (Equal(qprefix, pp_qprefix)) {
            String *templateargs = SwigType_templateargs(qt);
            List *parms = SwigType_parmlist(templateargs);

            String *pp_templateargs = SwigType_templateargs(pp_qt);
            List *pp_parms = SwigType_parmlist(pp_templateargs);

            if (template_debug) {
              Printf(stdout,
                     "        templateargs='%s' pp_templateargs='%s' parms_len=%d pp_parms_len=%d\n",
                     templateargs ? templateargs : "(null)",
                     pp_templateargs ? pp_templateargs : "(null)",
                     Len(parms),
                     Len(pp_parms));
            }

            int sub_priority = 0;
            if (match_partial_parmlists(parms, pp_parms, tscope, &sub_priority)) {
              match = PartiallySpecializedMatch;
              *specialization_priority = sub_priority + TEMPLATE_MATCH_PRIORITY;
            }

            Delete(pp_parms);
            Delete(pp_templateargs);
            Delete(parms);
            Delete(templateargs);
          }

          Delete(pp_qprefix);
          Delete(pp_tprefix);
          Delete(qprefix);
          Delete(tprefix);
        }

        Delete(pp_tsuffix);
        Delete(pp_qt);
        Delete(tsuffix);
        Delete(qt);
      }
    }
  }
  /*
  Printf(stdout, "      does_parm_match %2d %5d [%s] [%s]\n", match, *specialization_priority, type, partial_parm_type);
  */
  Delete(ty);
  return match;
}

/* -----------------------------------------------------------------------------
 * template_locate()
 *
 * Search for a template that matches name with given parameters.
 * ----------------------------------------------------------------------------- */

static Node *template_locate(String *name, Parm *instantiated_parms, String *symname, Symtab *tscope) {
  Node *n = 0;
  String *tname = 0;
  Node *templ;
  Symtab *primary_scope = 0;
  List *possiblepartials = 0;
  Parm *p;
  Parm *parms = 0;
  Parm *targs;
  ParmList *expandedparms;
  int *priorities_matrix = 0;
  int max_possible_partials = 0;
  int posslen = 0;

  if (template_debug) {
    tname = Copy(name);
    SwigType_add_template(tname, instantiated_parms);
    Printf(stdout, "\n");
    if (symname)
      Swig_diagnostic(cparse_file, cparse_line, "Template debug: Searching for match to: '%s' for instantiation of template named '%s'\n", tname, symname);
    else
      Swig_diagnostic(cparse_file, cparse_line, "Template debug: Searching for match to: '%s' for instantiation of empty template\n", tname);
    Delete(tname);
    tname = 0;
  }

  /* Search for primary (unspecialized) template */
  templ = Swig_symbol_clookup(name, 0);

  if (templ) {
    /* TODO: check that this is not a specialization (might be a user error specializing a template before a primary template), but note
     * https://stackoverflow.com/questions/9757642/wrapping-specialised-c-template-class-with-swig */
    if (template_debug) {
      Printf(stdout, "    found primary template <%s> '%s'\n", ParmList_str_defaultargs(Getattr(templ, "templateparms")), Getattr(templ, "name"));
    }

    tname = Copy(name);
    parms = CopyParmList(instantiated_parms);

    /* All template specializations must be in the primary template's scope, store the symbol table for this scope for specialization lookups */
    primary_scope = Getattr(templ, "sym:symtab");

    /* Add default values from primary template */
    targs = Getattr(templ, "templateparms");
    expandedparms = Swig_symbol_template_defargs(parms, targs, tscope, primary_scope);

    /* Qualify template parameters */
    p = expandedparms;
    while (p) {
      SwigType *ty = Getattr(p, "type");
      if (ty) {
        SwigType *nt = Swig_symbol_type_qualify(ty, tscope);
        Setattr(p, "type", nt);
        Delete(nt);
      }
      p = nextSibling(p);
    }
    SwigType_add_template(tname, expandedparms);

    /* Search for an explicit (exact) specialization. Example: template<> class name<int> { ... } */
    {
      if (template_debug) {
        Printf(stdout, "    searching for : '%s' (explicit specialization)\n", tname);
      }
      n = Swig_symbol_clookup_local(tname, primary_scope);
      if (!n) {
        SwigType *rname = Swig_symbol_typedef_reduce(tname, tscope);
        if (!Equal(rname, tname)) {
          if (template_debug) {
            Printf(stdout, "    searching for : '%s' (explicit specialization with typedef reduction)\n", rname);
          }
          n = Swig_symbol_clookup_local(rname, primary_scope);
        }
        Delete(rname);
      }
      if (n) {
        Node *tn;
        String *nodeType = nodeType(n);
        if (Equal(nodeType, "template")) {
          if (template_debug) {
            Printf(stdout, "    explicit specialization found: '%s'\n", Getattr(n, "name"));
          }
          goto success;
        }
        tn = Getattr(n, "template");
        if (tn) {
          /* Previously wrapped by a template instantiation */
          Node *previous_named_instantiation =
            GetFlag(n, "hidden") ? Getattr(n, "csym:nextSibling") : n; /* "hidden" is set when "sym:name" is a __dummy_ name */
          if (!symname) {
            /* Quietly ignore empty template instantiations if there is a previous (empty or non-empty) template instantiation */
            if (template_debug) {
              if (previous_named_instantiation)
                Printf(stdout,
                       "    previous instantiation with name '%s' found: '%s' - duplicate empty template instantiation ignored\n",
                       Getattr(previous_named_instantiation, "sym:name"),
                       Getattr(n, "name"));
              else
                Printf(stdout, "    previous empty template instantiation found: '%s' - duplicate empty template instantiation ignored\n", Getattr(n, "name"));
            }
            return 0;
          }
          /* Accept a second instantiation only if previous template instantiation is empty */
          if (previous_named_instantiation) {
            String *previous_name = Getattr(previous_named_instantiation, "name");
            String *previous_symname = Getattr(previous_named_instantiation, "sym:name");
            String *unprocessed_tname = Copy(name);
            SwigType_add_template(unprocessed_tname, instantiated_parms);

            if (template_debug)
              Printf(stdout, "    previous instantiation with name '%s' found: '%s' - duplicate instantiation ignored\n", previous_symname, Getattr(n, "name"));
            SWIG_WARN_NODE_BEGIN(n);
            Swig_warning(WARN_TYPE_REDEFINED,
                         cparse_file,
                         cparse_line,
                         "Duplicate template instantiation of '%s' with name '%s' ignored,\n",
                         SwigType_namestr(unprocessed_tname),
                         symname);
            Swig_warning(WARN_TYPE_REDEFINED,
                         Getfile(n),
                         Getline(n),
                         "previous instantiation of '%s' with name '%s'.\n",
                         SwigType_namestr(previous_name),
                         previous_symname);
            SWIG_WARN_NODE_END(n);

            Delete(unprocessed_tname);
            return 0;
          }
          if (template_debug)
            Printf(stdout,
                   "    previous empty template instantiation found: '%s' - using as duplicate instantiation overrides empty template instantiation\n",
                   Getattr(n, "name"));
          n = tn;
          goto success;
        }
        Swig_error(cparse_file, cparse_line, "'%s' is not defined as a template. (%s)\n", name, nodeType(n));
        Delete(tname);
        Delete(parms);
        return 0; /* Found a match, but it's not a template of any kind. */
      }
    }

    /* Search for partial specializations.
     * Example: template<typename T> class name<T *> { ... }

     * There are 3 types of template arguments:
     * (1) Template type arguments
     * (2) Template non type arguments
     * (3) Template template arguments
     * only (1) is really supported for partial specializations
     */

    /* Rank each template parameter against the desired template parameters then build a matrix of best matches */
    possiblepartials = NewList();
    {
      List *partials;

      partials = Getattr(templ, "partials"); /* note that these partial specializations do not include explicit specializations */
      if (partials) {
        Iterator pi;
        int parms_len = ParmList_len(parms); /* max parameters including defaulted parameters from primary template (ie max parameters) */
        int *priorities_row;
        max_possible_partials = Len(partials);
        priorities_matrix = (int *)Malloc(sizeof(int) * max_possible_partials * parms_len); /* slightly wasteful allocation for max possible matches */
        priorities_row = priorities_matrix;
        for (pi = First(partials); pi.item; pi = Next(pi)) {
          Parm *p = parms;
          int i = 1;
          Parm *partialparms = Getattr(pi.item, "partialparms");
          Parm *pp = partialparms;
          String *templcsymname = Getattr(pi.item, "templcsymname");
          if (template_debug) {
            Printf(stdout, "    checking match: '%s' (partial specialization)\n", templcsymname);
          }
          if (ParmList_len(partialparms) == parms_len) {
            int all_parameters_match = 1;
            while (p && pp) {
              SwigType *t;
              t = Getattr(p, "type");
              if (!t)
                t = Getattr(p, "value");
              if (t) {
                EMatch match = does_parm_match(t, Getattr(pp, "type"), tscope, priorities_row + i - 1);
                if (match < (int)PartiallySpecializedMatch) {
                  all_parameters_match = 0;
                  break;
                }
              }
              i++;
              p = nextSibling(p);
              pp = nextSibling(pp);
            }
            if (all_parameters_match) {
              Append(possiblepartials, pi.item);
              priorities_row += parms_len;
            }
          }
        }
      }
    }

    posslen = Len(possiblepartials);
    if (template_debug) {
      int i;
      if (posslen == 0)
        Printf(stdout, "    matched partials: NONE\n");
      else if (posslen == 1)
        Printf(stdout, "    chosen partial: '%s'\n", Getattr(Getitem(possiblepartials, 0), "templcsymname"));
      else {
        Printf(stdout, "    possibly matched partials:\n");
        for (i = 0; i < posslen; i++) {
          Printf(stdout, "      '%s'\n", Getattr(Getitem(possiblepartials, i), "templcsymname"));
        }
      }
    }

    if (posslen > 1) {
      /* Now go through all the possibly matched partial specialization templates and look for a non-ambiguous match.
       * Exact matches rank the highest and deduced parameters are ranked by how specialized they are, eg looking for
       * a match to const int *, the following rank (highest to lowest):
       *   const int * (exact match)
       *   const T *
       *   T *
       *   T
       *
       *   An ambiguous example when attempting to match as either specialization could match: %template() X<int *, double *>;
       *   template<typename T1, typename T2> class X {};  // primary template
       *   template<typename T1> class X<T1, double *> {}; // specialization (1)
       *   template<typename T2> class X<int *, T2> {};    // specialization (2)
       *
       */
      if (template_debug) {
        int row, col;
        int parms_len = ParmList_len(parms);
        Printf(stdout, "      parameter priorities matrix (%d parms):\n", parms_len);
        for (row = 0; row < posslen; row++) {
          int *priorities_row = priorities_matrix + row * parms_len;
          Printf(stdout, "        ");
          for (col = 0; col < parms_len; col++) {
            Printf(stdout, "%5d ", priorities_row[col]);
          }
          Printf(stdout, "\n");
        }
      }
      {
        int row, col;
        int parms_len = ParmList_len(parms);
        /* Printf(stdout, "      parameter priorities inverse matrix (%d parms):\n", parms_len); */
        for (col = 0; col < parms_len; col++) {
          int *priorities_col = priorities_matrix + col;
          int maxpriority = -1;
          /*
             Printf(stdout, "max_possible_partials: %d col:%d\n", max_possible_partials, col);
             Printf(stdout, "        ");
             */
          /* determine the highest rank for this nth parameter */
          for (row = 0; row < posslen; row++) {
            int *element_ptr = priorities_col + row * parms_len;
            int priority = *element_ptr;
            if (priority > maxpriority)
              maxpriority = priority;
            /* Printf(stdout, "%5d ", priority); */
          }
          /* Printf(stdout, "\n"); */
          /* flag all the parameters which equal the highest rank */
          for (row = 0; row < posslen; row++) {
            int *element_ptr = priorities_col + row * parms_len;
            int priority = *element_ptr;
            *element_ptr = (priority >= maxpriority) ? 1 : 0;
          }
        }
      }
      {
        int row, col;
        int parms_len = ParmList_len(parms);
        Iterator pi = First(possiblepartials);
        Node *chosenpartials = NewList();
        if (template_debug)
          Printf(stdout, "      priority flags matrix:\n");
        for (row = 0; row < posslen; row++) {
          int *priorities_row = priorities_matrix + row * parms_len;
          int highest_count = 0; /* count of highest priority parameters */
          for (col = 0; col < parms_len; col++) {
            highest_count += priorities_row[col];
          }
          if (template_debug) {
            Printf(stdout, "        ");
            for (col = 0; col < parms_len; col++) {
              Printf(stdout, "%5d ", priorities_row[col]);
            }
            Printf(stdout, "\n");
          }
          if (highest_count == parms_len) {
            Append(chosenpartials, pi.item);
          }
          pi = Next(pi);
        }
        if (Len(chosenpartials) > 0) {
          /* one or more best match found */
          Delete(possiblepartials);
          possiblepartials = chosenpartials;
          posslen = Len(possiblepartials);
        } else {
          /* no best match found */
          Delete(chosenpartials);
        }
      }
    }

    if (posslen > 0) {
      String *s = Getattr(Getitem(possiblepartials, 0), "templcsymname");
      n = Swig_symbol_clookup_local(s, primary_scope);
      if (posslen > 1) {
        int i;
        if (n) {
          Swig_warning(WARN_PARSE_TEMPLATE_AMBIG, cparse_file, cparse_line, "Instantiation of template '%s' is ambiguous,\n", SwigType_namestr(tname));
          Swig_warning(WARN_PARSE_TEMPLATE_AMBIG, Getfile(n), Getline(n), "  instantiation '%s' used,\n", SwigType_namestr(Getattr(n, "name")));
        }
        for (i = 1; i < posslen; i++) {
          String *templcsymname = Getattr(Getitem(possiblepartials, i), "templcsymname");
          Node *ignored_node = Swig_symbol_clookup_local(templcsymname, primary_scope);
          assert(ignored_node);
          Swig_warning(WARN_PARSE_TEMPLATE_AMBIG,
                       Getfile(ignored_node),
                       Getline(ignored_node),
                       "  instantiation '%s' ignored.\n",
                       SwigType_namestr(Getattr(ignored_node, "name")));
        }
      }
    }

    if (!n) {
      if (template_debug) {
        Printf(stdout, "    chosen primary template: '%s'\n", Getattr(templ, "name"));
      }
      n = templ;
    }
  } else {
    if (template_debug) {
      Printf(stdout, "    primary template not found\n");
    }
    /* Give up if primary (unspecialized) template not found as specializations will only exist if there is a primary template */
    n = 0;
  }

  if (!n) {
    Swig_error(cparse_file, cparse_line, "Template '%s' undefined.\n", name);
  } else if (n) {
    String *nodeType = nodeType(n);
    if (!Equal(nodeType, "template")) {
      Swig_error(cparse_file, cparse_line, "'%s' is not defined as a template. (%s)\n", name, nodeType);
      n = 0;
    }
  }
success:
  Delete(tname);
  Delete(possiblepartials);
  if ((template_debug) && (n)) {
    /*
    Printf(stdout, "Node: %p\n", n);
    Swig_print_node(n);
    */
    Printf(stdout, "    chosen template:'%s'\n", Getattr(n, "name"));
  }
  Delete(parms);
  Free(priorities_matrix);
  return n;
}

/* Replace the template parameters of function template 'n' in type 't' with the arguments in 'instantiated_parms'. */
static void replace_template_parms(SwigType *t, Node *n, ParmList *instantiated_parms) {
  int pass;
  /* Placeholders replace the names first, as in Swig_cparse_template_expand(), so that a name in an argument is kept */
  for (pass = 0; pass < 2; pass++) {
    Parm *tp = Getattr(n, "templateparms");
    Parm *ip = instantiated_parms;
    int position = 1;
    while (tp && ip) {
      String *tname = Getattr(tp, "name");
      SwigType *value = Getattr(ip, "type");
      if (!value)
        value = Getattr(ip, "value");
      if (tname && value) {
        String *placeholder = template_parm_placeholder(position);
        if (pass == 0) {
          SwigType_typename_replace(t, tname, placeholder);
        } else {
          SwigType_typename_replace(t, placeholder, value);
        }
        Delete(placeholder);
      }
      tp = nextSibling(tp);
      ip = nextSibling(ip);
      position++;
    }
  }
}

/* -----------------------------------------------------------------------------
 * instantiated_function_signature()
 *
 * The signature function template 'n' instantiates to with 'instantiated_parms', to compare overloads by: its parameter
 * types and member qualifiers.  'normalised' drops top level cv-qualifiers, as C++ treats 'f(const double)' as 'f(double)';
 * without it the parameters are as written, telling overloads C++ considers the same apart from a plain redeclaration.
 * ----------------------------------------------------------------------------- */

static String *instantiated_function_signature(Node *n, ParmList *instantiated_parms, int normalised) {
  String *sig = NewStringEmpty();
  SwigType *decl = Getattr(n, "decl");
  Parm *p;
  for (p = Getattr(n, "parms"); p; p = nextSibling(p)) {
    SwigType *t = Copy(Getattr(p, "type"));
    replace_template_parms(t, n, instantiated_parms);
    if (normalised)
      SwigType_remove_qualifier(t);
    Printf(sig, "%s|", t);
    Delete(t);
  }
  if (decl && SwigType_isfunction(decl)) {
    SwigType *rest = Copy(decl);
    SwigType *qualifiers = SwigType_pop_function_qualifiers(rest);
    if (qualifiers)
      Printf(sig, "%s", qualifiers);
    Delete(qualifiers);
    Delete(rest);
  }
  return sig;
}

/* The return type function template 'n' instantiates to with 'instantiated_parms'. */
static SwigType *instantiated_return_type(Node *n, ParmList *instantiated_parms) {
  SwigType *type = Swig_function_return_type(n);
  replace_template_parms(type, n, instantiated_parms);
  return type;
}

/* Whether function templates 'a' and 'b' return the same type once instantiated with 'instantiated_parms'. */
static int same_instantiated_return_type(Node *a, Node *b, ParmList *instantiated_parms) {
  SwigType *ta = instantiated_return_type(a, instantiated_parms);
  SwigType *tb = instantiated_return_type(b, instantiated_parms);
  int same = Equal(ta, tb);
  Delete(ta);
  Delete(tb);
  return same;
}

/* -----------------------------------------------------------------------------
 * check_constrained_overloads()
 *
 * Report an error, returning 1, when two function templates matched by a %template instantiate to the same signature,
 * whether constraints SWIG cannot evaluate tell them apart or C++ finds them ambiguous: wrapping both would mix up their
 * return types.  Overloads written alike with the same constraints, or differing only by top level cv-qualifiers with
 * the same return type, declare the same template, and are left for the redeclaration handling to collapse.
 * ----------------------------------------------------------------------------- */

static int check_constrained_overloads(List *matches, String *name, ParmList *instantiated_parms) {
  int i, j;
  int len = Len(matches);
  int reported = 0;
  for (i = 0; i < len && !reported; i++) {
    Node *ni = Getitem(matches, i);
    String *sigi = instantiated_function_signature(ni, instantiated_parms, 1);
    String *writteni = instantiated_function_signature(ni, instantiated_parms, 0);
    for (j = i + 1; j < len && !reported; j++) {
      Node *nj = Getitem(matches, j);
      String *sigj = instantiated_function_signature(nj, instantiated_parms, 1);
      String *writtenj = instantiated_function_signature(nj, instantiated_parms, 0);
      int constraints_differ = !Constraint_signatures_equal(ni, nj);
      if (Equal(sigi, sigj) && (constraints_differ || (!Equal(writteni, writtenj) && !same_instantiated_return_type(ni, nj, instantiated_parms)))) {
        String *tname = Copy(name);
        String *namestr;
        SwigType_add_template(tname, instantiated_parms);
        namestr = SwigType_namestr(tname);
        if (constraints_differ) {
          String *displayi = Constraint_display_str(ni);
          String *displayj = Constraint_display_str(nj);
          Swig_error(cparse_file,
                     cparse_line,
                     "Ambiguous template instantiation of '%s'. Overloaded declarations of '%s' with '%s' and '%s' instantiate to the same "
                     "function signature and SWIG does not evaluate constraints to choose between them.\n",
                     namestr,
                     name,
                     displayi,
                     displayj);
          Delete(displayi);
          Delete(displayj);
        } else {
          Swig_error(cparse_file,
                     cparse_line,
                     "Ambiguous template instantiation of '%s'. Overloaded declarations of '%s' instantiate to the same function signature, "
                     "which C++ makes an ambiguous call.\n",
                     namestr,
                     name);
        }
        Delete(namestr);
        Delete(tname);
        reported = 1;
      }
      Delete(sigj);
      Delete(writtenj);
    }
    Delete(sigi);
    Delete(writteni);
  }
  return reported;
}

/* Whether 'matches' already holds a declaration with the declarator and constraints of 'n'. */
static int already_matched(List *matches, Node *n) {
  Iterator mi;
  for (mi = First(matches); mi.item; mi = Next(mi)) {
    if (Equal(Getattr(n, "decl"), Getattr(mi.item, "decl")) && Constraint_signatures_equal(n, mi.item))
      return 1;
  }
  return 0;
}

/* The kinds of template parameter, so also of the template arguments they take. */
typedef enum { TemplateKindUnknown, TemplateKindType, TemplateKindNonType, TemplateKindTemplate } ETemplateKind;

/* -----------------------------------------------------------------------------
 * template_parameter_kind()
 *
 * The kind of template parameter 'tp': a type parameter such as 'typename T' or 'class... Ts', a template template
 * parameter such as 'template<class> class TT' or a non-type parameter such as 'int N' or 'auto... Vs'. Unknown for a
 * parameter with a type not declared to SWIG, such as 'std::size_t N' or the 'T V' of 'template<typename T, T V>',
 * which the parser takes to be a type parameter constrained by a concept of that name.
 * ----------------------------------------------------------------------------- */

static ETemplateKind template_parameter_kind(Parm *tp) {
  if (GetFlag(tp, "templatetemplate"))
    return TemplateKindTemplate;
  if (GetFlag(tp, "undeclaredconstraint"))
    return TemplateKindUnknown;
  return Parm_is_template_type_parm(tp) ? TemplateKindType : TemplateKindNonType;
}

/* -----------------------------------------------------------------------------
 * any_declaration()
 *
 * Checkfunc for Swig_symbol_clookup_check() that matches any declaration.  Unlike a lookup without a checkfunc, it
 * does not repeat Warning 315 for a using-declaration of a name that is not declared.
 * ----------------------------------------------------------------------------- */

static Node *any_declaration(Node *n) {
  return n;
}

/* -----------------------------------------------------------------------------
 * declaration_argument_kind()
 *
 * The kind of template argument, if known, that a name declared by 'n' makes: a type for a class, enum or typedef,
 * a template for a class or alias template and a value for a variable, function, enumerator or constant.
 * ----------------------------------------------------------------------------- */

static ETemplateKind declaration_argument_kind(Node *n) {
  String *nodetype = nodeType(n);
  if (Equal(nodetype, "class") || Equal(nodetype, "classforward") || Equal(nodetype, "enum") || Equal(nodetype, "enumforward"))
    return TemplateKindType;
  if (Equal(nodetype, "cdecl"))
    return Checkattr(n, "storage", "typedef") ? TemplateKindType : TemplateKindNonType;
  if (Equal(nodetype, "enumitem") || Equal(nodetype, "constant"))
    return TemplateKindNonType;
  if (Equal(nodetype, "template")) {
    /* A class or alias template is named as a template, a function template as a function */
    String *templatetype = Getattr(n, "templatetype");
    if (Equal(templatetype, "class") || Equal(templatetype, "classforward") || Checkattr(n, "storage", "typedef"))
      return TemplateKindTemplate;
    if (Equal(templatetype, "cdecl"))
      return TemplateKindNonType;
  }
  return TemplateKindUnknown;
}

/* -----------------------------------------------------------------------------
 * template_argument_kind()
 *
 * The kind of template parameter that 'p', an explicit template argument of a %template, is for: a type, a non-type
 * parameter for an expression or the name of a variable, function or enumerator, or a template template parameter for
 * the name of a class or alias template.  Unknown for a name that is not declared to SWIG, which could be any of them.
 * ----------------------------------------------------------------------------- */

static ETemplateKind template_argument_kind(Parm *p, Symtab *tscope) {
  SwigType *type = Getattr(p, "type");
  ETemplateKind kind = TemplateKindUnknown;
  Node *n;
  if (!type)
    return Getattr(p, "value") ? TemplateKindNonType : TemplateKindUnknown;
  if (GetFlag(p, "variablevalue"))
    return TemplateKindNonType;
  if (SwigType_type(type) != T_USER)
    return TemplateKindType;
  n = Swig_symbol_clookup_check(type, tscope, any_declaration);
  if (n) {
    kind = declaration_argument_kind(n);
  } else if (SwigType_istemplate(type)) {
    /* A template-id is a type when it names a specialization of a class or alias template */
    SwigType *prefix = SwigType_templateprefix(type);
    Node *tn = Swig_symbol_clookup_check(prefix, tscope, any_declaration);
    kind = tn ? declaration_argument_kind(tn) : TemplateKindUnknown;
    if (kind == TemplateKindTemplate)
      kind = TemplateKindType;
    Delete(prefix);
  } else if (SwigType_istypedef(type)) {
    kind = TemplateKindType;
  }
  return kind;
}

/* -----------------------------------------------------------------------------
 * template_argument_kind_accepted()
 *
 * Whether template parameter 'tp' takes 'p', an explicit template argument of a %template, that is whether 'p' is
 * for a template parameter of the same kind as 'tp' or could be, as for a name that is not declared to SWIG or a
 * parameter of unknown kind.
 * ----------------------------------------------------------------------------- */

static int template_argument_kind_accepted(Parm *tp, Parm *p, Symtab *tscope) {
  ETemplateKind kind = template_argument_kind(p, tscope);
  ETemplateKind parameter_kind = template_parameter_kind(tp);
  return kind == TemplateKindUnknown || parameter_kind == TemplateKindUnknown || kind == parameter_kind;
}

/* -----------------------------------------------------------------------------
 * template_arguments_accepted()
 *
 * Whether template parameters 'tparms' take the explicit template arguments 'instantiated_parms' of a %template, as
 * C++ requires of a function template for it to be considered: an argument of the parameter's kind for each parameter
 * up to the last without a default. There must be no more arguments than parameters, other than those a pack takes.
 * ----------------------------------------------------------------------------- */

static int template_arguments_accepted(ParmList *tparms, ParmList *instantiated_parms, Symtab *tscope) {
  Parm *pack = ParmList_find_variadic_parm(tparms, NULL);
  Parm *p = instantiated_parms;
  Parm *tp;
  if (pack) {
    /* The pack takes the arguments left over by the other parameters, which each take one */
    int absorbed = ParmList_len(instantiated_parms) - ParmList_len(tparms) + 1;
    if (absorbed < 0)
      return 0;
    for (tp = tparms; tp; tp = nextSibling(tp)) {
      int count = tp == pack ? absorbed : 1;
      for (; count > 0; count--, p = nextSibling(p)) {
        if (!template_argument_kind_accepted(tp, p, tscope))
          return 0;
      }
    }
    return 1;
  }
  for (tp = tparms; tp; tp = nextSibling(tp)) {
    if (p) {
      if (!template_argument_kind_accepted(tp, p, tscope))
        return 0;
      p = nextSibling(p);
    } else if (!Getattr(tp, "value")) {
      return 0;
    }
  }
  return !p;
}

/* -----------------------------------------------------------------------------
 * collect_function_template_matches()
 *
 * Append to 'matches', and mark for instantiation, each function template of 'name' whose template parameters take
 * 'instantiated_parms': with a pack if 'variadic', %ignore'd ones if 'ignored'.  The C symbol table chain from 'firstn'
 * is walked, as the target language one leaves ignored declarations out, where one could hide those still to be wrapped.
 * ----------------------------------------------------------------------------- */

static void collect_function_template_matches(Node *firstn, String *name, ParmList *instantiated_parms, Symtab *tscope, int variadic, int ignored,
                                              List *matches) {
  Node *n;
  for (n = firstn; n; n = Getattr(n, "csym:nextSibling")) {
    ParmList *tparmsfound;
    if (!Equal(nodeType(n), "template"))
      continue;
    if ((GetFlag(n, "feature:ignore") != 0) != (ignored != 0))
      continue;
    tparmsfound = Getattr(n, "templateparms");
    if ((ParmList_find_variadic_parm(tparmsfound, NULL) != 0) != (variadic != 0))
      continue;
    if (!template_arguments_accepted(tparmsfound, instantiated_parms, tscope))
      continue;
    /* A friend declaration and the definition it refers to are the same function template, so the chain
     * holds two nodes for it and only the first is instantiated. */
    if (already_matched(matches, n))
      continue;
    if (template_debug) {
      Printf(stdout, "    found: template <%s> '%s' (%s)\n", ParmList_str_defaultargs(tparmsfound), name, ParmList_str_defaultargs(Getattr(n, "parms")));
    }
    SetFlag(n, "instantiate");
    Append(matches, n);
  }
}

/* -----------------------------------------------------------------------------
 * Swig_cparse_template_locate()
 *
 * Search for a template that matches name with given parameters and mark it for instantiation.
 * For class templates marks the specialized template should there be one.
 * For function templates marks all the unspecialized templates even if specialized
 * templates exists.
 * ----------------------------------------------------------------------------- */

Node *Swig_cparse_template_locate(String *name, Parm *instantiated_parms, String *symname, Symtab *tscope) {
  Node *match = 0;
  Node *n = template_locate(name, instantiated_parms, symname, tscope); /* this function does what we want for class templates */

  if (n) {
    String *nodeType = nodeType(n);
    assert(Equal(nodeType, "template"));
    String *templatetype = Getattr(n, "templatetype");

    if (Equal(templatetype, "concept")) {
      Swig_error(
        cparse_file, cparse_line, "%%template not allowed on concept '%s' - concepts cannot be instantiated like class or function templates.\n", name);
      return 0;
    } else if (Equal(templatetype, "class") || Equal(templatetype, "classforward")) {
      Node *primary = Getattr(n, "primarytemplate");
      Parm *tparmsfound = Getattr(primary ? primary : n, "templateparms");
      int specialized = !tparmsfound; /* fully specialized (an explicit specialization) */
      int variadic = ParmList_variadic_parm(tparmsfound) != 0;
      match = n;
      if (!specialized) {
        if (!variadic && (ParmList_len(instantiated_parms) > ParmList_len(tparmsfound))) {
          Swig_error(cparse_file, cparse_line, "Too many template parameters. Maximum of %d.\n", ParmList_len(tparmsfound));
          match = 0;
        } else if (ParmList_len(instantiated_parms) < ParmList_numrequired(tparmsfound) - (variadic ? 1 : 0)) { /* Variadic parameter is optional */
          Swig_error(cparse_file,
                     cparse_line,
                     "Not enough template parameters specified. Minimum of %d required.\n",
                     (ParmList_numrequired(tparmsfound) - (variadic ? 1 : 0)));
          match = 0;
        }
      }
      if (match)
        SetFlag(n, "instantiate");
    } else {
      Node *firstn = 0;
      List *matches = NewList();
      /* If not a class template we must have a function template.
         The template found is not necessarily the one we want when dealing with templated
         functions. We don't want any specialized function templates as they won't have
         the default parameters. Let's look for the unspecialized template. Also make sure
         the number of template parameters is correct as it is possible to overload a
         function template with different numbers of template parameters. */

      if (template_debug) {
        Printf(stdout, "    Not a class template, seeking all appropriate primary function templates\n");
      }

      firstn = Swig_symbol_clookup_local(name, 0);
      /* Match every overload, variadic ones only if nothing else matches (the pack can be mid-list, as C++20 [dcl.fct]/19
       * appends invented parameters) and %ignore'd ones last, so that ignoring one overload leaves the others instantiable. */
      {
        int ignored;
        for (ignored = 0; ignored < 2 && Len(matches) == 0; ignored++) {
          collect_function_template_matches(firstn, name, instantiated_parms, tscope, 0, ignored, matches);
          if (Len(matches) == 0)
            collect_function_template_matches(firstn, name, instantiated_parms, tscope, 1, ignored, matches);
        }
        if (Len(matches) > 0)
          match = Getitem(matches, 0);
      }

      if (!match) {
        Swig_error(cparse_file, cparse_line, "No matching function template '%s' found.\n", name);
      } else if (Len(matches) > 1 && check_constrained_overloads(matches, name, instantiated_parms)) {
        Iterator mi;
        for (mi = First(matches); mi.item; mi = Next(mi))
          Delattr(mi.item, "instantiate");
        match = 0;
      }
      Delete(matches);
    }
  }

  return match;
}

/* -----------------------------------------------------------------------------
 * merge_parameters()
 *
 * expanded_templateparms are the template parameters passed to %template.
 * This function adds missing parameter name and type attributes from the chosen
 * template (templateparms).
 *
 * Grab the parameter names from templateparms.
 * Non-type template parameters have no type information in expanded_templateparms.
 * Grab them from templateparms.
 *
 * When templateparms contains a variadic pack that is not the last element
 * (C++20 abbreviated function templates with an explicit pack and an 'auto' parm
 * place the invented type template parameter after the pack per [dcl.fct]/19),
 * the pairing absorbs the middle entries of expanded_templateparms with the pack
 * and pairs the trailing entries with the templateparms after the pack.
 *
 * Return 1 if there are variadic template parameters, 0 otherwise.
 * ----------------------------------------------------------------------------- */

static int merge_parameters(ParmList *expanded_templateparms, ParmList *templateparms) {
  int variadic_pos = 0;
  Parm *variadic = ParmList_find_variadic_parm(templateparms, &variadic_pos);
  Parm *p = expanded_templateparms;
  Parm *tp = templateparms;
  if (!variadic) {
    while (p && tp) {
      Setattr(p, "name", Getattr(tp, "name"));
      if (!Getattr(p, "type"))
        Setattr(p, "type", Getattr(tp, "type"));
      p = nextSibling(p);
      tp = nextSibling(tp);
    }
    return 0;
  }
  {
    int i = 0;
    int tp_len = ParmList_len(templateparms);
    int p_len = ParmList_len(expanded_templateparms);
    int absorbed = p_len - tp_len + 1;          /* variadic absorbs this many user args */
    int absorbed_end = variadic_pos + absorbed; /* exclusive */
    /* Leading non-variadics pair one to one. */
    while (p && i < variadic_pos) {
      Setattr(p, "name", Getattr(tp, "name"));
      if (!Getattr(p, "type"))
        Setattr(p, "type", Getattr(tp, "type"));
      p = nextSibling(p);
      tp = nextSibling(tp);
      ++i;
    }
    /* Pack absorbs entries [variadic_pos, variadic_pos + absorbed). */
    while (p && i < absorbed_end) {
      Setattr(p, "name", Getattr(variadic, "name"));
      if (!Getattr(p, "type"))
        Setattr(p, "type", Getattr(variadic, "type"));
      p = nextSibling(p);
      ++i;
    }
    /* Trailing non-variadics (e.g. invented auto parms) pair one to one with
     * the templateparms entries after the pack. */
    tp = nextSibling(variadic);
    while (p && tp) {
      Setattr(p, "name", Getattr(tp, "name"));
      if (!Getattr(p, "type"))
        Setattr(p, "type", Getattr(tp, "type"));
      p = nextSibling(p);
      tp = nextSibling(tp);
    }
  }
  return 1;
}

/* -----------------------------------------------------------------------------
 * use_mark_defaults()
 *
 * Mark and use all the template parameters that are expanded from a default value
 * ----------------------------------------------------------------------------- */

static void use_mark_defaults(ParmList *defaults) {
  Parm *tp = defaults;
  while (tp) {
    Setattr(tp, "default", "1");
    Setattr(tp, "type", Getattr(tp, "value"));
    tp = nextSibling(tp);
  }
}

/* -----------------------------------------------------------------------------
 * use_mark_specialized_defaults()
 *
 * Modify extra defaulted parameters ready for adding to specialized template parameters list
 * ----------------------------------------------------------------------------- */

static void use_mark_specialized_defaults(ParmList *defaults) {
  Parm *tp = defaults;
  while (tp) {
    Setattr(tp, "default", "1");
    Setattr(tp, "type", Getattr(tp, "value"));
    Delattr(tp, "name");
    tp = nextSibling(tp);
  }
}

/* -----------------------------------------------------------------------------
 * expand_defaults()
 *
 * Replace parameter types in default argument values, example:
 * input:  int K,int T,class C=Less<(K)>
 * output: int K,int T,class C=Less<(int)>
 * ----------------------------------------------------------------------------- */

static void expand_defaults(ParmList *expanded_templateparms) {
  Parm *tp;
  for (tp = expanded_templateparms; tp; tp = nextSibling(tp)) {
    /* Only a default value is in the template's scope, an explicit template argument cannot refer to the parameters */
    if (Getattr(tp, "default")) {
      Parm *p;
      int position = 0;
      String *tv = Getattr(tp, "value");
      if (!tv)
        tv = Getattr(tp, "type");
      /* The names are replaced by position first, so that a name in a value is not replaced too.  For example:
           template<class T, class U, class V = T> struct X;
           %template(XU) X<U, int>;
         The default 'T' becomes 'U', which is not then replaced by 'int'. */
      ParmList_replace_names_positional(tv, expanded_templateparms, tp);
      for (p = expanded_templateparms; p != tp; p = nextSibling(p)) {
        ++position;
        if (Getattr(p, "name")) {
          String *dollar = NewStringf("$%d", position);
          String *value = Getattr(p, "value");
          if (!value)
            value = Getattr(p, "type");
          Replace(tv, dollar, value, DOH_REPLACE_NUMBER_END);
          Delete(dollar);
        }
      }
    }
  }
}

/* -----------------------------------------------------------------------------
 * Swig_cparse_template_parms_expand()
 *
 * instantiated_parms: template parameters passed to %template
 * primary: primary template node
 *
 * Expand the instantiated_parms and return a parameter list with default
 * arguments filled in where necessary.
 * ----------------------------------------------------------------------------- */

ParmList *Swig_cparse_template_parms_expand(ParmList *instantiated_parms, Node *primary, Node *templ) {
  ParmList *expanded_templateparms = CopyParmList(instantiated_parms);
  String *templatetype = Getattr(primary, "templatetype");
  /* A class template's parameters are those of the primary template, a function template's those of the overload */
  int classtemplate = Equal(templatetype, "class") || Equal(templatetype, "classforward");
  ParmList *templateparms = Getattr(classtemplate ? primary : templ, "templateparms");
  int variadic = merge_parameters(expanded_templateparms, templateparms);

  /* Add default arguments from the template */
  if (!variadic) {
    ParmList *defaults_start = ParmList_nth_parm(templateparms, ParmList_len(instantiated_parms));
    if (defaults_start) {
      ParmList *defaults = CopyParmList(defaults_start);
      use_mark_defaults(defaults);
      expanded_templateparms = ParmList_join(expanded_templateparms, defaults);
      expand_defaults(expanded_templateparms);
    }
  }

  return expanded_templateparms;
}

/* -----------------------------------------------------------------------------
 * Swig_cparse_template_partialargs_expand()
 *
 * partially_specialized_parms: partially specialized template parameters
 * primary: primary template node
 * templateparms: primary template parameters (providing the defaults)
 *
 * Expand the partially_specialized_parms and return a parameter list with default
 * arguments filled in where necessary.
 * ----------------------------------------------------------------------------- */

ParmList *Swig_cparse_template_partialargs_expand(ParmList *partially_specialized_parms, Node *primary, ParmList *templateparms) {
  ParmList *expanded_templateparms = CopyParmList(partially_specialized_parms);
  String *templatetype = Getattr(primary, "templatetype");

  if (Equal(templatetype, "class") || Equal(templatetype, "classforward")) {
    /* Class template */
    int variadic = ParmList_variadic_parm(templateparms) ? 1 : 0;
    /* Add default arguments from primary template */
    if (!variadic) {
      ParmList *defaults_start = ParmList_nth_parm(templateparms, ParmList_len(partially_specialized_parms));
      if (defaults_start) {
        ParmList *defaults = CopyParmList(defaults_start);
        use_mark_specialized_defaults(defaults);
        expanded_templateparms = ParmList_join(expanded_templateparms, defaults);
        expand_defaults(expanded_templateparms);
      }
    }
  } else {
    /* Function template */
    /* TODO: Default template parameters support was only added in C++11 */
  }

  return expanded_templateparms;
}
