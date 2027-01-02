%module cpp11_std_unordered_set

%include <std_string.i>
%include <std_unordered_set.i>

%template(UnorderedSetInt) std::unordered_set<int>;
%template(UnorderedSetString) std::unordered_set<std::string>;

%inline %{
std::unordered_set<int> identity_unordered_set(std::unordered_set<int> v) { return v; }
%}
