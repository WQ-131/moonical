// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "WQ-131/moonical"

version = "0.1.0"

readme = "README.mbt.md"

repository = "https://github.com/WQ-131/moonical"

license = "Apache-2.0"

keywords = [ "icalendar", "ics", "rfc5545", "rrule", "calendar" ]

preferred_target = "native"

supported_targets = "+native+js+wasm+wasm-gc"

description = "RFC 5545 iCalendar parser, writer, validator, and recurrence engine for MoonBit"

import {
  "moonbitlang/async@0.21.0",
}
