///|
fn usage() -> String {
  (
    #|MoonIcal - RFC 5545 calendar toolkit
    #|
    #|Usage:
    #|  moonical validate <file.ics> [--strict] [--json]
    #|  moonical format <file.ics> [--write]
    #|  moonical list <file.ics>
    #|  moonical to-json <file.ics>
    #|  moonical from-json <file.json>
    #|  moonical expand <file.ics> --from <datetime> --to <datetime> [--limit N]
    #|  moonical freebusy <file.ics> --from <datetime> --to <datetime> [--limit N]
    #|
    #|DATE-TIME accepts 20260101T090000Z or 2026-01-01T09:00:00Z.
  )
}

///|
fn flag_value(args : Array[String], name : String) -> String? {
  for index in 0..<(args.length() - 1) {
    if args[index] == name {
      return Some(args[index + 1])
    }
  }
  None
}

///|
fn parse_limit(args : Array[String]) -> Int {
  match flag_value(args, "--limit") {
    Some(value) => {
      if value == "" {
        @abort.abort("--limit must be a positive integer")
      }
      let mut number = 0
      for ch in value {
        if ch < '0' || ch > '9' {
          @abort.abort("--limit must be a positive integer")
        }
        number = number * 10 + ch.to_int() - '0'.to_int()
      }
      if number <= 0 {
        @abort.abort("--limit must be a positive integer")
      }
      number
    }
    None => 1000
  }
}

///|
fn parse_window(args : Array[String]) -> (@ical.DateTime, @ical.DateTime) {
  let from_text = flag_value(args, "--from").unwrap_or_else(() => {
    @abort.abort("missing --from")
  })
  let to_text = flag_value(args, "--to").unwrap_or_else(() => {
    @abort.abort("missing --to")
  })
  let from = match @ical.DateTime::parse(from_text) {
    Ok(value) => value
    Err(error) => @abort.abort("invalid --from: \{error}")
  }
  let until = match @ical.DateTime::parse(to_text) {
    Ok(value) => value
    Err(error) => @abort.abort("invalid --to: \{error}")
  }
  (from, until)
}

///|
async fn load(path : String) -> @ical.Calendar {
  let text = @fs.read_file(path).text()
  match @ical.parse_calendar(text) {
    Ok(calendar) => calendar
    Err(error) =>
      @abort.abort(
        "\{path}:\{error.line}:\{error.column}: \{error.code}: \{error.message}",
      )
  }
}

///|
fn print_diagnostics(diagnostics : Array[@ical.Diagnostic]) -> Unit {
  for item in diagnostics {
    let severity = if item.severity is @ical.Error {
      "error"
    } else {
      "warning"
    }
    let location = if item.line > 0 { ":\{item.line}" } else { "" }
    println(
      "\{severity}[\{item.code}] \{item.path}\{location}: \{item.message}",
    )
  }
}

///|
async fn main {
  let raw = @env.args()
  let args = raw[1:].to_owned()
  if args.length() < 2 || args[0] == "help" || args[0] == "--help" {
    println(usage())
    return
  }
  let command = args[0]
  let path = args[1]
  let calendar = if command == "from-json" {
    let text = @fs.read_file(path).text()
    match @ical.calendar_from_json(text) {
      Ok(value) => value
      Err(error) => @abort.abort("invalid MoonIcal JSON: \{error}")
    }
  } else {
    load(path)
  }
  match command {
    "validate" => {
      let diagnostics = calendar.validate()
      let strict = args.any(value => value == "--strict")
      let json_output = args.any(value => value == "--json")
      let failed = @ical.diagnostics_have_errors(diagnostics) ||
        (strict && @ical.diagnostics_have_warnings(diagnostics))
      if json_output {
        println(@ical.diagnostics_to_json_string(diagnostics))
      } else {
        print_diagnostics(diagnostics)
      }
      if failed {
        @abort.abort("validation failed")
      } else if !json_output {
        println("valid: \{calendar.root.children("VEVENT").length()} event(s)")
      }
    }
    "format" => {
      let formatted = @ical.Calendar::{ root: calendar.root.canonicalized() }.to_ical()
      if args.any(value => value == "--write") {
        @fs.write_file(path, formatted)
        println("formatted \{path}")
      } else {
        println(formatted)
      }
    }
    "list" =>
      for index, event in calendar.root.children("VEVENT") {
        let uid = event.first("UID").map(p => p.value).unwrap_or("(no UID)")
        let start = event
          .first("DTSTART")
          .map(p => p.value)
          .unwrap_or("(no DTSTART)")
        let summary = event
          .first("SUMMARY")
          .map(p => @ical.unescape_text(p.value))
          .unwrap_or("(no summary)")
        println("\{index + 1}. \{start}  \{summary}  [\{uid}]")
      }
    "to-json" => println(calendar.to_json_string())
    "from-json" => println(calendar.to_ical())
    "expand" => {
      let (from, until) = parse_window(args)
      let limit = parse_limit(args)
      match calendar.occurrences(from, until, limit~) {
        Ok(values) =>
          for value in values {
            println(
              "\{value.start.to_ical()} / \{value.finish.to_ical()}  \{value.summary}  [\{value.uid}]",
            )
          }
        Err(error) => @abort.abort(error)
      }
    }
    "freebusy" => {
      let (from, until) = parse_window(args)
      let limit = parse_limit(args)
      match calendar.busy_periods(from, until, limit~) {
        Ok(values) =>
          for value in values {
            println("\{value.start.to_ical()}/\{value.finish.to_ical()}")
          }
        Err(error) => @abort.abort(error)
      }
    }
    _ => @abort.abort("unknown command '\{command}'\n\n\{usage()}")
  }
}
