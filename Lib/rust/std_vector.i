/* -----------------------------------------------------------------------------
 * std_vector.i
 *
 * Minimal std::vector<T> wrapper support for Rust.
 * ----------------------------------------------------------------------------- */

%{
#include <stdexcept>
#include <vector>
%}

%include <std_except.i>

namespace std {

%define SWIG_RUST_STD_VECTOR_INTERNAL(CTYPE...)
%typemap(rustbody) vector< CTYPE > %{
  pub fn len(&self) -> usize {
    self.size() as usize
  }

  pub fn is_empty(&self) -> bool {
    self.empty()
  }

  pub fn indices(&self) -> std::ops::Range<usize> {
    0..self.len()
  }

  pub fn iter(&self) -> impl Iterator<Item = $rusttemplarg0> + '_ {
    self.indices().map(move |index| self.getitemcopy(index as i32))
  }
%}

%typemap(rusttraits) vector< CTYPE > %{
impl<'a> IntoIterator for &'a $rustclassname {
  type Item = $rusttemplarg0;
  type IntoIter = Box<dyn Iterator<Item = Self::Item> + 'a>;

  fn into_iter(self) -> Self::IntoIter {
    Box::new(self.iter())
  }
}
%}
%enddef

SWIG_RUST_STD_VECTOR_INTERNAL(T)

template<class T> class vector {
public:
  typedef size_t size_type;
  typedef ptrdiff_t difference_type;
  typedef T value_type;
  typedef value_type *pointer;
  typedef const value_type *const_pointer;
  typedef value_type &reference;
  typedef const value_type &const_reference;

  vector();
  vector(const vector &other);

  void clear();
  void push_back(const T &x);
  size_type size() const;
  bool empty() const;
  size_type capacity() const;
  void reserve(size_type n);

  %extend {
    T getitemcopy(int index) const SWIG_RUST_THROW_OUT_OF_RANGE {
      if (index >= 0 && index < (int)$self->size())
        return (*$self)[index];
      throw std::out_of_range("index");
    }

    const T &getitem(int index) const SWIG_RUST_THROW_OUT_OF_RANGE {
      if (index >= 0 && index < (int)$self->size())
        return (*$self)[index];
      throw std::out_of_range("index");
    }

    void setitem(int index, const T &value) SWIG_RUST_THROW_OUT_OF_RANGE {
      if (index >= 0 && index < (int)$self->size()) {
        (*$self)[index] = value;
        return;
      }
      throw std::out_of_range("index");
    }
  }
};

}
