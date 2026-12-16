mod rust_std_shared_ptr;

use rust_std_shared_ptr::*;

struct Visitor;

impl RustSharedVisitorDirector for Visitor {
    fn visit_ref(&mut self, thing: &RustSharedThing) -> std::os::raw::c_int {
        thing.get_value()
    }

    fn visit_ptr(&mut self, thing: Option<&mut RustSharedThing>) -> std::os::raw::c_int {
        match thing {
            Some(thing) => {
                let old = thing.get_value();
                thing.set_value(old + 1);
                old
            }
            None => 100,
        }
    }
}

fn check(actual: i64, expected: i64, what: &str) {
    if actual != expected {
        panic!("{}: expected {}, got {}", what, expected, actual);
    }
}

fn main() {
    // Shared pointer return and plain constructor give the same kind of proxy
    let made = rust_make_shared_thing(11).expect("thing");
    check(made.get_value() as i64, 11, "method on shared pointer return");
    check(made.value() as i64, 11, "member of shared pointer return");
    let mut created = RustSharedThing::new_1(7);
    check(created.get_value() as i64, 7, "method on constructed proxy");
    check(rust_shared_thing_value(&created) as i64, 7, "constructed proxy as shared pointer");
    check(rust_shared_thing_value(&made) as i64, 11, "shared pointer return as shared pointer");
    check(rust_shared_thing_value_by_ref(&made) as i64, 11, "shared pointer return by reference");
    check(rust_shared_thing_value_by_ptr(Some(&created)) as i64, 7, "constructed proxy by pointer");
    check(rust_shared_thing_value_by_ptr(None) as i64, -1, "null pointer");
    rust_shared_thing_set(&made, 23);
    check(made.get_value() as i64, 23, "updated through shared pointer");
    created.set_value(8);
    check(rust_shared_thing_value(&created) as i64, 8, "updated through method");

    // Each proxy holds one reference
    check(rust_shared_thing_use_count(&created) as i64, 1, "constructed use count");
    let mut holder = RustSharedHolder::new(5);
    let shared = holder.get_shared().expect("shared");
    check(rust_shared_thing_use_count(&shared) as i64, 2, "use count with holder");
    let shared_again = holder.thing().expect("member");
    check(rust_shared_thing_use_count(&shared) as i64, 3, "use count with member copy");
    drop(shared_again);
    check(rust_shared_thing_use_count(&shared) as i64, 2, "use count after drop");
    holder.set_thing(&created);
    check(rust_shared_thing_use_count(&created) as i64, 2, "use count after set");
    check(rust_shared_thing_use_count(&shared) as i64, 1, "use count after replace");

    // Borrowed views of a shared pointer class
    check(holder.get_ref().get_value() as i64, 8, "borrowed reference");
    {
        let mut view = holder.get_ptr().expect("pointer");
        view.with_mut(|thing| thing.set_value(9));
        check(rust_shared_thing_value(&view) as i64, 9, "borrowed pointer as shared pointer");
    }
    check(created.get_value() as i64, 9, "update through borrowed pointer");
    check(rust_shared_thing_use_count(&created) as i64, 2, "use count after views");
    drop(holder);
    check(rust_shared_thing_use_count(&created) as i64, 1, "use count after holder drop");

    // Derived shared pointer class used as its base
    let mut derived = RustSharedDerived::new(3);
    check(derived.extra() as i64, 6, "derived member");
    check(derived.as_RustSharedThing().get_value() as i64, 3, "upcast method");
    check(rust_shared_thing_value(&derived.as_RustSharedThing()) as i64, 3, "upcast as shared pointer");
    check(rust_shared_thing_use_count(&derived.as_RustSharedThing()) as i64, 2, "upcast use count");
    derived.as_RustSharedThing_mut().with_mut(|thing| thing.set_value(4));
    check(rust_shared_thing_value_by_ref(&derived.as_RustSharedThing()) as i64, 4, "update through upcast");

    // A null shared pointer has no proxy
    if rust_make_null_shared_thing().is_some() {
        panic!("expected no proxy for a null shared pointer");
    }

    // Director arguments of a shared pointer class
    let mut visitor = RustSharedVisitorDirectorOwned::from_proxy(RustSharedVisitor::new(), Visitor);
    check(rust_shared_visit(visitor.as_proxy_mut(), 10) as i64, 131, "director arguments");

    for i in 0..1000 {
        let thing = RustSharedThing::new_1(i);
        let copy = rust_make_shared_thing(i).expect("thing");
        check(rust_shared_thing_value(&thing) as i64 + rust_shared_thing_value(&copy) as i64, 2 * i as i64, "loop");
    }
}
