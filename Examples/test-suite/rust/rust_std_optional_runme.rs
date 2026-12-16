mod rust_std_optional;

fn main() {
    let some = rust_std_optional::rust_make_optional_thing(19);
    match some {
        Some(value) => {
            if value.get_value() != 19 {
                panic!("expected optional value 19");
            }
            if rust_std_optional::rust_optional_thing_value(Some(value)) != 19 {
                panic!("expected optional input value 19");
            }
        }
        None => panic!("expected optional value"),
    }

    if rust_std_optional::rust_make_empty_optional_thing().is_some() {
        panic!("expected empty optional");
    }
    if rust_std_optional::rust_optional_thing_value(None) != -1 {
        panic!("expected empty optional input marker");
    }

    if rust_std_optional::rust_make_optional_int(true) != Some(42) || rust_std_optional::rust_make_optional_int(false).is_some() {
        panic!("expected optional int returns");
    }
    if rust_std_optional::rust_optional_int_value(Some(7)) != 7 || rust_std_optional::rust_optional_int_value(None) != -1 {
        panic!("expected optional int inputs");
    }
    if rust_std_optional::rust_optional_double_ref_value(Some(2.5)) != 2.5 || rust_std_optional::rust_optional_double_ref_value(None) != -1.0 {
        panic!("expected optional double reference inputs");
    }
    if rust_std_optional::rust_make_optional_string(true).as_deref() != Some("text") || rust_std_optional::rust_make_optional_string(false).is_some() {
        panic!("expected optional string returns");
    }
    if rust_std_optional::rust_optional_string_length(Some("four".to_string())) != 4 || rust_std_optional::rust_optional_string_length(None) != 0 {
        panic!("expected optional string inputs");
    }

    let mut holder = rust_std_optional::RustOptionalHolder::new();
    if holder.flag().is_some() || holder.level().is_some() || holder.name().is_some() || holder.thing().is_some() {
        panic!("expected empty optional members");
    }
    holder.set_flag(Some(true));
    holder.set_level(Some(0.5));
    holder.set_name(Some("name".to_string()));
    holder.set_thing(Some(rust_std_optional::RustOptionalThing::new_1(3)));
    if holder.flag() != Some(true) || holder.level() != Some(0.5) || holder.name().as_deref() != Some("name") {
        panic!("expected optional members to be set");
    }
    if holder.thing().map(|thing| thing.get_value()) != Some(3) {
        panic!("expected optional class member to be set");
    }
    holder.set_level(None);
    if holder.level().is_some() {
        panic!("expected optional member to be cleared");
    }

    if rust_std_optional::rust_optional_color_next(Some(rust_std_optional::RustOptionalColor::RustOptionalRed)) != Some(rust_std_optional::RustOptionalColor::RustOptionalGreen) {
        panic!("expected optional enum round trip");
    }
    if rust_std_optional::rust_optional_color_next(None).is_some() {
        panic!("expected empty optional enum");
    }

    let mut callback = rust_std_optional::RustOptionalCallbackDirectorOwned::from_proxy(
        rust_std_optional::RustOptionalCallback::new(),
        RecordingCallback { calls: Vec::new() },
    );
    rust_std_optional::rust_optional_notify(callback.as_proxy_mut(), true);
    rust_std_optional::rust_optional_notify(callback.as_proxy_mut(), false);
    let calls = &callback.director().calls;
    if calls.len() != 2 {
        panic!("expected two optional director callbacks");
    }
    if calls[0] != (Some(3), Some(1.5), Some("name".to_string()), Some(rust_std_optional::RustOptionalColor::RustOptionalGreen), Some(9)) {
        panic!("expected present optional director arguments");
    }
    if calls[1] != (None, None, None, None, None) {
        panic!("expected empty optional director arguments");
    }
}

type OptionalCall = (Option<i32>, Option<f64>, Option<String>, Option<rust_std_optional::RustOptionalColor>, Option<i32>);

struct RecordingCallback {
    calls: Vec<OptionalCall>,
}

impl rust_std_optional::RustOptionalCallbackDirector for RecordingCallback {
    fn notify(
        &mut self,
        count: Option<i32>,
        level: Option<f64>,
        name: Option<String>,
        color: Option<rust_std_optional::RustOptionalColor>,
        thing: Option<rust_std_optional::RustOptionalThing>,
    ) {
        self.calls.push((count, level, name, color, thing.map(|thing| thing.get_value())));
    }
}
