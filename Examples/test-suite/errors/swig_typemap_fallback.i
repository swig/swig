%module xxx

%typemap(in, emptykw="") Wheel "/* in Wheel */"

%typemap(check) Wheel w1 "$typemap(in:nosuchkw, Wheel)"
%typemap(check) Wheel w2 "$typemap(in:nosuchkw, fallback=in:otherkw, Wheel)"
%typemap(check) Wheel w3 "$typemap(in:nosuchkw, Wheel, fallback=in)"
%typemap(check) Wheel w4 "$typemap(in:nosuchkw, fallback=, Wheel)"
%typemap(check) Wheel w5 "$typemap(in:nosuchkw, fallback=in)"
%typemap(check) Wheel w6 "$typemap(in:emptykw, fallback=in:nosuchkw, Wheel)"
%typemap(check) Wheel w7 "$typemap(in:nosuchkw, fallback = , Wheel)"

struct Wheel {};
void spin(Wheel w1, Wheel w2, Wheel w3, Wheel w4, Wheel w5, Wheel w6, Wheel w7);
