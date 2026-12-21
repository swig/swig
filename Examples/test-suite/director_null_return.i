%module(directors="1") director_null_return

// A director method returning a pointer for which the target language returns its null
// value, such as None in Python, must be converted to a null C++ pointer.

%warnfilter(SWIGWARN_TYPEMAP_DIRECTOROUT_PTR) NullReturnBase::get_pointer;

%feature("director") NullReturnBase;

%inline %{
struct NullReturnBase {
  virtual ~NullReturnBase() {}
  virtual NullReturnBase *get_pointer() const { return 0; }
};

// Calls the virtual method, so that a target language override is called via the director
bool is_null_via_director(const NullReturnBase *b) { return b->get_pointer() == 0; }
%}
