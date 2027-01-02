%module cpp11_std_unordered_multiset

%include <std_unordered_multiset.i>

%template(UnorderedMultiSetInt) std::unordered_multiset<int>;

%inline %{
std::unordered_multiset<int> identity_unordered_multiset(std::unordered_multiset<int> v) { return v; }
%}
