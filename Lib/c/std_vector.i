/* -----------------------------------------------------------------------------
 * std_vector.i
 *
 * SWIG typemaps for std::vector
 * ----------------------------------------------------------------------------- */

%include <std_common.i>

%{
#include <vector>
%}

// Range-based for loop support in the C++ wrapper class, to use after get() and size() are declared.
// operator*() is a template, so that the class compiles when get() has no C++ wrapper, as for an element type without one.
%define SWIG_STD_VECTOR_CONST_ITERATOR
%proxycode %{
  class const_iterator {
    const $cxxclassname *vector_;
    size_t index_;
  public:
    const_iterator(const $cxxclassname *vector, size_t index) : vector_(vector), index_(index) {}
    template <typename Vector = $cxxclassname> auto operator*() const -> decltype(static_cast<const Vector *>(vector_)->get(0)) {
      return static_cast<const Vector *>(vector_)->get(static_cast<int>(index_));
    }
    const_iterator &operator++() { ++index_; return *this; }
    bool operator!=(const const_iterator &other) const { return index_ != other.index_; }
  };
  const_iterator begin() const { return const_iterator(this, 0); }
  const_iterator end() const { return const_iterator(this, size()); }
  const_iterator cbegin() const { return begin(); }
  const_iterator cend() const { return end(); }
%}
%enddef

namespace std {

    template<class T> class vector {
      public:
        typedef size_t size_type;
        typedef ptrdiff_t difference_type;
        typedef T value_type;
        typedef value_type* pointer;
        typedef const value_type* const_pointer;
        typedef value_type& reference;
        typedef const value_type& const_reference;

        vector();
        vector(const vector& other);

        size_type size() const;
        size_type capacity() const;
        void reserve(size_type n);
        bool empty() const;
        void clear();
        void push_back(const value_type& x);
        %extend {
            const_reference get(int i) const throw (std::out_of_range) {
                int size = int(self->size());
                if (i>=0 && i<size)
                    return (*self)[i];
                else
                    throw std::out_of_range("vector index out of range");
            }
            void set(int i, const value_type& val) throw (std::out_of_range) {
                int size = int(self->size());
                if (i>=0 && i<size)
                    (*self)[i] = val;
                else
                    throw std::out_of_range("vector index out of range");
            }
            SWIG_STD_VECTOR_CONST_ITERATOR
        }
    };

    // bool specialization
    template<> class vector<bool> {
      public:
        typedef size_t size_type;
        typedef ptrdiff_t difference_type;
        typedef bool value_type;
        typedef value_type* pointer;
        typedef const value_type* const_pointer;
        typedef value_type& reference;
        typedef bool const_reference;

        vector();
        vector(size_type n);
        vector(const vector& other);

        size_type size() const;
        size_type capacity() const;
        void reserve(size_type n);
        bool empty() const;
        void clear();
        void push_back(bool x);
        %extend {
            bool get(int i) const throw (std::out_of_range) {
                int size = int(self->size());
                if (i>=0 && i<size)
                    return (*self)[i];
                else
                    throw std::out_of_range("vector index out of range");
            }
            void set(int i, bool val) throw (std::out_of_range) {
                int size = int(self->size());
                if (i>=0 && i<size)
                    (*self)[i] = val;
                else
                    throw std::out_of_range("vector index out of range");
            }
            SWIG_STD_VECTOR_CONST_ITERATOR
        }
    };
}
