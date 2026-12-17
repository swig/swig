%module(directors="1") rust_std_optional

%feature("director") RustOptionalCallback;

%include <std_optional.i>

%inline %{
#include <optional>

struct RustOptionalThing {
  RustOptionalThing() : value(0) {
  }
  RustOptionalThing(int value) : value(value) {
  }
  int get_value() const {
    return value;
  }
  int value;
};
%}

%optional(RustOptionalThing)

%inline %{
std::optional<RustOptionalThing> rust_make_optional_thing(int value) {
  return RustOptionalThing(value);
}

std::optional<RustOptionalThing> rust_make_empty_optional_thing() {
  return std::nullopt;
}

int rust_optional_thing_value(std::optional<RustOptionalThing> value) {
  return value ? value->get_value() : -1;
}
%}

%inline %{
std::optional<int> rust_make_optional_int(bool present) {
  return present ? std::optional<int>(42) : std::nullopt;
}

int rust_optional_int_value(std::optional<int> value) {
  return value ? *value : -1;
}

double rust_optional_double_ref_value(const std::optional<double> &value) {
  return value ? *value : -1.0;
}

std::optional<std::string> rust_make_optional_string(bool present) {
  return present ? std::optional<std::string>("text") : std::nullopt;
}

size_t rust_optional_string_length(std::optional<std::string> value) {
  return value ? value->size() : 0;
}

struct RustOptionalHolder {
  std::optional<bool> flag;
  std::optional<double> level;
  std::optional<std::string> name;
  std::optional<RustOptionalThing> thing;
};
%}

%inline %{
enum RustOptionalColor { RustOptionalRed = 1, RustOptionalGreen = 2 };
%}

%optional_enum(RustOptionalColor)

%inline %{
std::optional<RustOptionalColor> rust_optional_color_next(std::optional<RustOptionalColor> color) {
  if (!color)
    return std::nullopt;
  return *color == RustOptionalRed ? RustOptionalGreen : RustOptionalRed;
}
%}

%inline %{
class RustOptionalCallback {
public:
  virtual ~RustOptionalCallback() {}
  virtual void notify(std::optional<int> count, const std::optional<double> &level, std::optional<std::string> name,
                      std::optional<RustOptionalColor> color, const std::optional<RustOptionalThing> &thing) = 0;
};

void rust_optional_notify(RustOptionalCallback &callback, bool present) {
  if (present)
    callback.notify(3, 1.5, std::string("name"), RustOptionalGreen, RustOptionalThing(9));
  else
    callback.notify(std::nullopt, std::nullopt, std::nullopt, std::nullopt, std::nullopt);
}
%}
