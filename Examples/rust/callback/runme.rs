mod messages;

use messages::{DeviceBus, DeviceServiceDirector};
use std::os::raw::c_int;

struct CallbackService {
    enabled: bool,
    last_id: String,
    last_value: c_int,
}

impl DeviceServiceDirector for CallbackService {
    fn cmdEnableDevice(&mut self, enabled: bool) {
        self.enabled = enabled;
    }

    fn cmdSetValue(&mut self, id: String, value: c_int) {
        self.last_id = id;
        self.last_value = value;
    }
}

fn main() {
    // The helper owns the C++ bus and the callback object it stores, so neither can be dropped before the other
    let mut bus = DeviceBus::try_create_with_director(CallbackService {
        enabled: false,
        last_id: String::new(),
        last_value: 0,
    })
    .expect("expected DeviceBus");

    bus.sendEnable(true);
    bus.sendValue("temperature".to_string(), 23);

    if !bus.director().enabled {
        panic!("expected enable callback");
    }
    if bus.director().last_id != "temperature" || bus.director().last_value != 23 {
        panic!("expected value callback");
    }
}
