///|
pub(all) enum Severity {
  Error
  Warning
} derive(Eq, Debug)

///|
pub(all) struct Diagnostic {
  severity : Severity
  code : String
  message : String
  path : String
  line : Int
} derive(Eq, Debug)

///|
struct SerializableDiagnostic {
  severity : String
  code : String
  message : String
  path : String
  line : Int
} derive(ToJson)

///|
struct SerializableValidationReport {
  valid : Bool
  error_count : Int
  warning_count : Int
  diagnostics : Array[SerializableDiagnostic]
} derive(ToJson)

///|
fn diagnostic(
  severity : Severity,
  code : String,
  message : String,
  path : String,
  line? : Int = 0,
) -> Diagnostic {
  { severity, code, message, path, line }
}

///|
fn validate_singleton(
  component : Component,
  name : String,
  path : String,
  output : Array[Diagnostic],
) -> Unit {
  let values = component.all(name)
  if values.length() > 1 {
    output.push(
      diagnostic(
        Error,
        "DUPLICATE_PROPERTY",
        "\{name} must not appear more than once",
        path,
        line=values[1].line,
      ),
    )
  }
}

///|
fn known_tzids(calendar : Calendar) -> Array[String] {
  let result : Array[String] = []
  for timezone in calendar.root.children("VTIMEZONE") {
    match timezone.first("TZID") {
      Some(property) => result.push(property.value)
      None => ()
    }
  }
  result
}

///|
fn property_is_date(property : Property) -> Bool {
  property.value.length() == 8 ||
  property
  .parameter("VALUE")
  .map(values => values.any(value => ascii_upper(value) == "DATE"))
  .unwrap_or(false)
}

///|
fn validate_tzid_use(
  property : Property,
  path : String,
  output : Array[Diagnostic],
) -> Unit {
  if property.parameter("TZID") is Some(_) {
    if property_is_date(property) {
      output.push(
        diagnostic(
          Error,
          "TZID_ON_DATE",
          "TZID must not be applied to a DATE value",
          path,
          line=property.line,
        ),
      )
    } else if property.value.has_suffix("Z") {
      output.push(
        diagnostic(
          Error,
          "TZID_ON_UTC",
          "TZID must not be applied to a UTC DATE-TIME value",
          path,
          line=property.line,
        ),
      )
    }
  }
}

///|
fn validate_token(
  event : Component,
  name : String,
  allowed : Array[String],
  path : String,
  output : Array[Diagnostic],
) -> Unit {
  match event.first(name) {
    Some(property) if !allowed.any(value => value == ascii_upper(property.value)) =>
      output.push(
        diagnostic(
          Error,
          "BAD_\{name}",
          "\{name} contains an unsupported value '\{property.value}'",
          path,
          line=property.line,
        ),
      )
    _ => ()
  }
}

///|
fn validate_event(
  calendar : Calendar,
  event : Component,
  index : Int,
  output : Array[Diagnostic],
) -> Unit {
  let path = "VCALENDAR/VEVENT[\{index}]"
  for
    name in [
      "UID", "DTSTAMP", "DTSTART", "DTEND", "DURATION", "RRULE", "SUMMARY", "RECURRENCE-ID",
      "STATUS", "TRANSP",
    ] {
    validate_singleton(event, name, path, output)
  }
  if event.first("UID") is None {
    output.push(diagnostic(Error, "MISSING_UID", "VEVENT requires UID", path))
  }
  validate_token(
    event,
    "STATUS",
    ["TENTATIVE", "CONFIRMED", "CANCELLED"],
    path,
    output,
  )
  validate_token(event, "TRANSP", ["OPAQUE", "TRANSPARENT"], path, output)
  match event.first("DTSTART") {
    None =>
      output.push(
        diagnostic(Error, "MISSING_DTSTART", "VEVENT requires DTSTART", path),
      )
    Some(property) =>
      match property_datetime(property) {
        Err(error) =>
          output.push(
            diagnostic(Error, "BAD_DTSTART", error, path, line=property.line),
          )
        Ok(start) =>
          match event_duration(event, start) {
            Err(error) =>
              output.push(diagnostic(Error, "BAD_DURATION", error, path))
            Ok(value) if event.first("DTEND") is Some(_) && value <= 0L =>
              output.push(
                diagnostic(
                  Error,
                  "NON_POSITIVE_DTEND",
                  "DTEND must be later than DTSTART",
                  path,
                ),
              )
            Ok(value) if event.first("DURATION") is Some(_) && value <= 0L =>
              output.push(
                diagnostic(
                  Error,
                  "NON_POSITIVE_DURATION",
                  "VEVENT DURATION must be positive",
                  path,
                ),
              )
            _ => ()
          }
      }
  }
  match (event.first("DTSTART"), event.first("DTEND")) {
    (Some(start), Some(finish)) => {
      if property_is_date(start) != property_is_date(finish) {
        output.push(
          diagnostic(
            Error,
            "VALUE_TYPE_MISMATCH",
            "DTEND must use the same DATE or DATE-TIME value type as DTSTART",
            path,
            line=finish.line,
          ),
        )
      }
      validate_tzid_use(finish, path, output)
    }
    _ => ()
  }
  match event.first("DTSTART") {
    Some(property) => validate_tzid_use(property, path, output)
    None => ()
  }
  for name in ["RDATE", "EXDATE"] {
    for property in event.all(name) {
      validate_tzid_use(property, path, output)
      match property_datetimes(property) {
        Err(error) =>
          output.push(
            diagnostic(Error, "BAD_\{name}", error, path, line=property.line),
          )
        Ok(_) => ()
      }
    }
  }
  match event.first("RRULE") {
    Some(property) =>
      match parse_rrule(property.value) {
        Err(error) =>
          output.push(
            diagnostic(
              Error,
              error.code,
              error.message,
              path,
              line=property.line,
            ),
          )
        Ok(_) => ()
      }
    None => ()
  }
  let tzids = known_tzids(calendar)
  for property in event.properties {
    match property.parameter("TZID") {
      Some([tzid, ..]) if !tzids.any(value => value == tzid) =>
        output.push(
          diagnostic(
            Warning,
            "UNKNOWN_TZID",
            "TZID '\{tzid}' has no VTIMEZONE definition; it will be preserved but not resolved",
            path,
            line=property.line,
          ),
        )
      _ => ()
    }
  }
}

///|
pub fn Calendar::validate(self : Calendar) -> Array[Diagnostic] {
  let output : Array[Diagnostic] = []
  if self.root.name != "VCALENDAR" {
    output.push(
      diagnostic(
        Error,
        "BAD_ROOT",
        "root component must be VCALENDAR",
        self.root.name,
      ),
    )
    return output
  }
  validate_singleton(self.root, "VERSION", "VCALENDAR", output)
  validate_singleton(self.root, "PRODID", "VCALENDAR", output)
  match self.root.first("VERSION") {
    None =>
      output.push(
        diagnostic(
          Error,
          "MISSING_VERSION",
          "VCALENDAR requires VERSION:2.0",
          "VCALENDAR",
        ),
      )
    Some(property) if property.value != "2.0" =>
      output.push(
        diagnostic(
          Error,
          "BAD_VERSION",
          "only iCalendar version 2.0 is supported",
          "VCALENDAR",
          line=property.line,
        ),
      )
    _ => ()
  }
  if self.root.first("PRODID") is None {
    output.push(
      diagnostic(
        Error,
        "MISSING_PRODID",
        "VCALENDAR requires PRODID",
        "VCALENDAR",
      ),
    )
  }
  let uids : Map[String, Int] = Map([])
  for index, event in self.root.children("VEVENT") {
    validate_event(self, event, index, output)
    match event.first("UID") {
      Some(property) if property.value == "" =>
        output.push(
          diagnostic(
            Error,
            "EMPTY_UID",
            "UID must not be empty",
            "VCALENDAR/VEVENT[\{index}]",
            line=property.line,
          ),
        )
      Some(property) =>
        match uids.get(property.value) {
          Some(previous) if event.first("RECURRENCE-ID") is None =>
            output.push(
              diagnostic(
                Warning,
                "DUPLICATE_UID",
                "UID also appears in VEVENT[\{previous}]",
                "VCALENDAR/VEVENT[\{index}]",
                line=property.line,
              ),
            )
          _ => uids[property.value] = index
        }
      None => ()
    }
  }
  output
}

///|
pub fn diagnostics_have_errors(diagnostics : Array[Diagnostic]) -> Bool {
  diagnostics.any(item => item.severity is Error)
}

///|
pub fn diagnostics_have_warnings(diagnostics : Array[Diagnostic]) -> Bool {
  diagnostics.any(item => item.severity is Warning)
}

///|
/// Serialize diagnostics using a stable, tool-friendly JSON report schema.
pub fn diagnostics_to_json_string(
  diagnostics : Array[Diagnostic],
  indent? : Int = 2,
) -> String {
  let error_count = diagnostics.filter(item => item.severity is Error).length()
  let warning_count = diagnostics.length() - error_count
  let report : SerializableValidationReport = {
    valid: error_count == 0,
    error_count,
    warning_count,
    diagnostics: diagnostics.map(item => SerializableDiagnostic::{
      severity: if item.severity is Error {
        "error"
      } else {
        "warning"
      },
      code: item.code,
      message: item.message,
      path: item.path,
      line: item.line,
    }),
  }
  @json.to_json(report).stringify(indent~)
}
