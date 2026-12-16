mod rust_director_nspace;

use rust_director_nspace::outer::{
    NamespacedReceiverDirector, NamespacedReceiverDirectorHandle,
};
use std::os::raw::c_int;

struct RustNamespaced {
    total: c_int,
}

impl NamespacedReceiverDirector for RustNamespaced {
    fn receive(&mut self, arg0: c_int) -> c_int {
        self.total += arg0;
        self.total * 2
    }
}

fn main() {
    let mut receiver = rust_director_nspace::outer::NamespacedReceiver::new();
    let mut handle = NamespacedReceiverDirectorHandle::connect(&mut receiver, RustNamespaced { total: 0 });

    if handle.call_receive(5) != 10 {
        panic!("expected namespaced Rust director callback");
    }
    if handle.call_receive(7) != 24 {
        panic!("expected namespaced Rust director state to remain alive");
    }
    if handle.director().total != 12 {
        panic!("expected namespaced director state");
    }

    let mut other = rust_director_nspace::other::NamespacedReceiver::new();
    let mut other_handle = rust_director_nspace::other::NamespacedReceiverDirectorHandle::connect(&mut other, OtherNamespaced);
    if other_handle.call_receive(4) != 40 {
        panic!("expected director callback for the class of the same name in another namespace");
    }
    drop(other_handle);
    if rust_director_nspace::other_kind_value(&mut other, rust_director_nspace::other::Kind::KindOne, rust_director_nspace::outer::Kind::KindTwo) != 3 {
        panic!("expected enums of the same name in different namespaces");
    }
}

struct OtherNamespaced;

impl rust_director_nspace::other::NamespacedReceiverDirector for OtherNamespaced {
    fn receive(&mut self, arg0: c_int) -> c_int {
        arg0 * 10
    }
}
