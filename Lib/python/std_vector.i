/*
  Vectors
*/

%fragment("StdVectorTraits","header",fragment="StdSequenceTraits")
%{
  namespace swig {
    template <class T>
    struct traits_reserve<std::vector<T> > {
      static void reserve(std::vector<T> &seq, typename std::vector<T>::size_type n) {
        seq.reserve(n);
      }
    };

    template <class T>
    struct traits_asptr<std::vector<T> >  {
      static int asptr(PyObject *obj, std::vector<T> **vec) {
	return traits_asptr_stdseq<std::vector<T> >::asptr(obj, vec);
      }
    };
    
    template <class T>
    struct traits_from<std::vector<T> > {
      static PyObject *from(const std::vector<T>& vec) {
	return traits_from_stdseq<std::vector<T> >::from(vec);
      }
    };
  }
%}

// Use value_type for the element type as it is also right for the partial specializations of std::vector
%define %swig_vector_typing(VectorType...)
  %typemap(pytyping, import="collections.abc", out="typing.Tuple[$typemap(pytyping:out, fallback=pytyping, VectorType::value_type), ...]") VectorType, VectorType const &
    "collections.abc.Iterable[$typemap(pytyping, VectorType::value_type)]"
%enddef

%define %swig_vector_methods(Type...)
  %swig_vector_typing(Type)
  %swig_sequence_methods(Type)
%enddef

%define %swig_vector_methods_val(Type...)
  %swig_vector_typing(Type)
  %swig_sequence_methods_val(Type);
%enddef

%include <std/std_vector.i>
