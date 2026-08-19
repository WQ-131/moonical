///|
test "Gregorian date arithmetic covers leap years and negative epochs" {
  let leap = @moonical.Date::{ year: 2024, month: 2, day: 29 }
  assert_true(leap.is_valid())
  assert_eq(leap.add_days(1), @moonical.Date::{ year: 2024, month: 3, day: 1 })
  assert_eq(
    @moonical.Date::{ year: 1970, month: 1, day: 1 }.to_day_number(),
    0L,
  )
  assert_eq(@moonical.Date::from_day_number(-1L), @moonical.Date::{
    year: 1969,
    month: 12,
    day: 31,
  })
  assert_eq(@moonical.Date::{ year: 2026, month: 8, day: 17 }.weekday(), 1)
}

///|
test "DATE-TIME parses basic and ISO convenience forms" {
  guard @moonical.DateTime::parse("20260819T123456Z") is Ok(basic) else {
    fail("parse failed")
  }
  guard @moonical.DateTime::parse("2026-08-19T12:34:56Z") is Ok(extended) else {
    fail("parse failed")
  }
  assert_eq(basic, extended)
  assert_eq(basic.to_ical(), "20260819T123456Z")
  assert_true(@moonical.DateTime::parse("20260230T120000Z") is Err(_))
}

///|
test "UTC-OFFSET values parse, serialize, and convert instants" {
  let east = @moonical.UtcOffset::parse_ical("+0530").unwrap()
  let west = @moonical.UtcOffset::parse_ical("-044530").unwrap()
  assert_eq(east.seconds, 19800)
  assert_eq(east.to_ical(), "+0530")
  assert_eq(west.seconds, -17130)
  assert_eq(west.to_ical(), "-044530")
  assert_true(@moonical.UtcOffset::parse_ical("-0000") is Err(_))
  assert_true(@moonical.UtcOffset::parse_ical("+2460") is Err(_))
  let local_datetime = @moonical.DateTime::{
    date: { year: 2026, month: 8, day: 19 },
    time: { hour: 12, minute: 30, second: 0 },
    zone: east.to_timezone(),
  }
  assert_eq(
    @moonical.DateTime::from_unix_seconds(local_datetime.to_unix_seconds()).to_ical(),
    "20260819T070000Z",
  )
}

///|
test "content lines unfold and retain parameters" {
  let source = "ATTENDEE;CN=Alice;ROLE=REQ-PARTICIPANT:mailto:alice@exam\r\n ple.com\r\n"
  guard @moonical.unfold_lines(source) is Ok([(_, line)]) else {
    fail("unfold failed")
  }
  assert_eq(
    line, "ATTENDEE;CN=Alice;ROLE=REQ-PARTICIPANT:mailto:alice@example.com",
  )
  guard @moonical.parse_content_line(line) is Ok(property) else {
    fail("content-line parse failed")
  }
  assert_eq(property.name, "ATTENDEE")
  assert_eq(property.parameter("cn"), Some(["Alice"]))
  assert_eq(property.value, "mailto:alice@example.com")
}

///|
test "RFC 6868 parameter escapes roundtrip quotes, carets, and newlines" {
  let source = "ATTENDEE;CN=Alice^'s^^Desk^nNorth:mailto:alice@example.com"
  guard @moonical.parse_content_line(source) is Ok(property) else {
    fail("content-line parse failed")
  }
  assert_eq(property.parameter("CN"), Some(["Alice\"s^Desk\nNorth"]))
  assert_eq(property.to_content_line(), source)
  assert_eq(@moonical.unescape_parameter_value("keep^xend^"), "keep^xend^")
}

///|
test "calendar roundtrip preserves the component tree" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nBEGIN:VEVENT\r\nUID:one@example\r\nDTSTART:20260819T090000Z\r\nSUMMARY:Planning\\, phase 1\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  guard @moonical.parse_calendar(source) is Ok(calendar) else {
    fail("calendar parse failed")
  }
  assert_eq(calendar.root.children("VEVENT").length(), 1)
  let rendered = calendar.to_ical()
  guard @moonical.parse_calendar(rendered) is Ok(reparsed) else {
    fail("calendar reparse failed")
  }
  assert_eq(reparsed, calendar)
}

///|
test "structured JSON roundtrip preserves extension data" {
  let calendar = @moonical.Calendar::new()
  calendar.root.add_property(
    @moonical.Property::new("X-MOONICAL-COLOR", "blue"),
  )
  let encoded = calendar.to_json_string()
  guard @moonical.calendar_from_json(encoded) is Ok(decoded) else {
    fail("JSON decode failed")
  }
  assert_eq(decoded, calendar)
}

///|
test "UTF-8 content-line folding counts octets and unfolds losslessly" {
  let line = "SUMMARY:你好世界"
  let folded = @moonical.fold_content_line(line, width=10)
  assert_eq(folded, "SUMMARY:\r\n 你好世\r\n 界")
  guard @moonical.unfold_lines(folded) is Ok([(_, unfolded)]) else {
    fail("unfold failed")
  }
  assert_eq(unfolded, line)
}

///|
test "parser rejects mismatched and unclosed components" {
  let mismatched = "BEGIN:VCALENDAR\r\nEND:VEVENT\r\n"
  guard @moonical.parse_calendar(mismatched) is Err(error) else {
    fail("expected parse error")
  }
  assert_eq(error.code, "MISMATCHED_END")
  let unclosed = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n"
  guard @moonical.parse_calendar(unclosed) is Err(error) else {
    fail("expected parse error")
  }
  assert_eq(error.code, "UNCLOSED_COMPONENT")
}

///|
test "RRULE parser rejects conflicting limits" {
  guard @moonical.parse_rrule("FREQ=DAILY;COUNT=2;UNTIL=20260103T000000Z")
    is Err(error) else {
    fail("expected conflict")
  }
  assert_eq(error.code, "COUNT_UNTIL")
  assert_true(@moonical.parse_rrule("FREQ=MONTHLY;BYDAY=0MO") is Err(_))
}

///|
test "daily recurrence honors interval and count" {
  guard @moonical.parse_rrule("FREQ=DAILY;INTERVAL=2;COUNT=4") is Ok(rule) else {
    fail("rule parse failed")
  }
  guard @moonical.DateTime::parse("20260101T090000Z") is Ok(start) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20260101T000000Z") is Ok(from) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20260131T000000Z") is Ok(until) else {
    fail("date parse failed")
  }
  guard rule.between(start, from, until) is Ok(values) else {
    fail("expand failed")
  }
  assert_eq(values.map(value => value.to_ical()), [
    "20260101T090000Z", "20260103T090000Z", "20260105T090000Z", "20260107T090000Z",
  ])
}

///|
test "monthly BYDAY and negative BYSETPOS select last weekday" {
  guard @moonical.parse_rrule(
      "FREQ=MONTHLY;COUNT=3;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1",
    )
    is Ok(rule) else {
    fail("rule parse failed")
  }
  guard @moonical.DateTime::parse("20260101T090000Z") is Ok(start) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20260101T000000Z") is Ok(from) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20260401T000000Z") is Ok(until) else {
    fail("date parse failed")
  }
  guard rule.between(start, from, until) is Ok(values) else {
    fail("expand failed")
  }
  assert_eq(values.map(value => value.to_ical()), [
    "20260130T090000Z", "20260227T090000Z", "20260331T090000Z",
  ])
}

///|
test "yearly recurrence skips invalid February 29 in non-leap years" {
  guard @moonical.parse_rrule("FREQ=YEARLY;COUNT=3") is Ok(rule) else {
    fail("rule parse failed")
  }
  guard @moonical.DateTime::parse("20240229T120000Z") is Ok(start) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20240101T000000Z") is Ok(from) else {
    fail("date parse failed")
  }
  guard @moonical.DateTime::parse("20330101T000000Z") is Ok(until) else {
    fail("date parse failed")
  }
  guard rule.between(start, from, until) is Ok(values) else {
    fail("expand failed")
  }
  assert_eq(values.map(value => value.to_ical()), [
    "20240229T120000Z", "20280229T120000Z", "20320229T120000Z",
  ])
}

///|
test "duration parse and format roundtrip" {
  assert_eq(@moonical.parse_duration("P2DT3H4M5S"), Ok(183845L))
  assert_eq(@moonical.format_duration(183845L), "P2DT3H4M5S")
  assert_eq(@moonical.parse_duration("-PT30M"), Ok(-1800L))
  assert_true(@moonical.parse_duration("P1M") is Err(_))
}

///|
test "PERIOD supports explicit ends, durations, and intersections" {
  let first = @moonical.Period::parse("20260101T090000Z/PT2H").unwrap()
  let second = @moonical.Period::parse("20260101T100000Z/20260101T130000Z").unwrap()
  assert_eq(first.duration(), 7200L)
  assert_true(first.overlaps(second))
  assert_eq(
    first.intersection(second).unwrap().to_ical(),
    "20260101T100000Z/20260101T110000Z",
  )
  assert_true(@moonical.Period::parse("20260101T090000Z/-PT1H") is Err(_))
}

///|
test "RRULE parser enforces RFC part combinations" {
  assert_true(@moonical.parse_rrule("FREQ=WEEKLY;BYMONTHDAY=1") is Err(_))
  assert_true(@moonical.parse_rrule("FREQ=DAILY;BYWEEKNO=1") is Err(_))
  assert_true(@moonical.parse_rrule("FREQ=WEEKLY;BYDAY=1MO") is Err(_))
  assert_true(@moonical.parse_rrule("FREQ=MONTHLY;BYSETPOS=1") is Err(_))
}

///|
test "calendar occurrences combine RRULE RDATE and EXDATE" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nBEGIN:VEVENT\r\nUID:standup@example\r\nDTSTART:20260101T090000Z\r\nDURATION:PT30M\r\nRRULE:FREQ=DAILY;COUNT=4\r\nRDATE:20260110T090000Z\r\nEXDATE:20260103T090000Z\r\nSUMMARY:Standup\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  guard @moonical.parse_calendar(source) is Ok(calendar) else {
    fail("parse failed")
  }
  guard @moonical.DateTime::parse("20260101T000000Z") is Ok(from) else {
    fail("date failed")
  }
  guard @moonical.DateTime::parse("20260131T000000Z") is Ok(until) else {
    fail("date failed")
  }
  guard calendar.occurrences(from, until) is Ok(values) else {
    fail("occurrences failed")
  }
  assert_eq(values.map(value => value.start.to_ical()), [
    "20260101T090000Z", "20260102T090000Z", "20260104T090000Z", "20260110T090000Z",
  ])
  assert_eq(values[0].finish.to_ical(), "20260101T093000Z")
}

///|
test "busy periods merge overlapping and adjacent events" {
  let calendar = @moonical.Calendar::new()
  guard @moonical.DateTime::parse("20260101T090000Z") is Ok(first) else {
    fail("date failed")
  }
  guard @moonical.DateTime::parse("20260101T093000Z") is Ok(second) else {
    fail("date failed")
  }
  calendar.root.add_component(
    @moonical.Component::event("one", first, duration_seconds=3600L),
  )
  calendar.root.add_component(
    @moonical.Component::event("two", second, duration_seconds=3600L),
  )
  guard @moonical.DateTime::parse("20260101T000000Z") is Ok(from) else {
    fail("date failed")
  }
  guard @moonical.DateTime::parse("20260102T000000Z") is Ok(until) else {
    fail("date failed")
  }
  guard calendar.busy_periods(from, until) is Ok([period]) else {
    fail("busy failed")
  }
  assert_eq(period.start.to_ical(), "20260101T090000Z")
  assert_eq(period.finish.to_ical(), "20260101T103000Z")
}

///|
test "cancelled and transparent events follow occurrence and busy semantics" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nBEGIN:VEVENT\r\nUID:opaque@example\r\nDTSTART:20260101T090000Z\r\nDURATION:PT1H\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:free@example\r\nDTSTART:20260101T110000Z\r\nDURATION:PT1H\r\nTRANSP:TRANSPARENT\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:cancelled@example\r\nDTSTART:20260101T130000Z\r\nDURATION:PT1H\r\nSTATUS:CANCELLED\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  let calendar = @moonical.parse_calendar(source).unwrap()
  let from = @moonical.DateTime::parse("20260101T000000Z").unwrap()
  let until = @moonical.DateTime::parse("20260102T000000Z").unwrap()
  let occurrences = calendar.occurrences(from, until).unwrap()
  assert_eq(occurrences.map(item => item.uid), [
    "opaque@example", "free@example",
  ])
  let busy = calendar.busy_periods(from, until).unwrap()
  assert_eq(busy.length(), 1)
  assert_eq(busy[0].start.to_ical(), "20260101T090000Z")
  assert_eq(busy[0].finish.to_ical(), "20260101T100000Z")
}

///|
test "occurrence windows use closed-open boundaries" {
  let calendar = @moonical.Calendar::new()
  let at_start = @moonical.DateTime::parse("20260101T090000Z").unwrap()
  let at_end = @moonical.DateTime::parse("20260101T100000Z").unwrap()
  calendar.root.add_component(@moonical.Component::event("inside", at_start))
  calendar.root.add_component(@moonical.Component::event("outside", at_end))
  assert_eq(calendar.occurrences(at_start, at_end).unwrap().length(), 1)
}

///|
test "validator reports required fields and bad recurrence rules" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:1.0\r\nBEGIN:VEVENT\r\nDTSTART;TZID=Unknown/Place:20260101T090000\r\nRRULE:FREQ=DAILY;COUNT=0\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  guard @moonical.parse_calendar(source) is Ok(calendar) else {
    fail("parse failed")
  }
  let diagnostics = calendar.validate()
  assert_true(@moonical.diagnostics_have_errors(diagnostics))
  assert_true(diagnostics.any(item => item.code == "MISSING_UID"))
  assert_true(diagnostics.any(item => item.code == "BAD_COUNT"))
  assert_true(diagnostics.any(item => item.code == "UNKNOWN_TZID"))
}

///|
test "validator enforces event value types, tokens, and timezone usage" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nBEGIN:VEVENT\r\nUID:bad-shape@example\r\nDTSTART;VALUE=DATE;TZID=Europe/Paris:20260101\r\nDTEND:20260101T120000Z\r\nSTATUS:DRAFT\r\nTRANSP:FREE\r\nRDATE:not-a-date\r\nEND:VEVENT\r\nBEGIN:VEVENT\r\nUID:zero@example\r\nDTSTART:20260101T130000Z\r\nDURATION:PT0S\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  let diagnostics = @moonical.parse_calendar(source).unwrap().validate()
  for
    code in [
      "TZID_ON_DATE", "VALUE_TYPE_MISMATCH", "BAD_STATUS", "BAD_TRANSP", "BAD_RDATE",
      "NON_POSITIVE_DURATION",
    ] {
    assert_true(diagnostics.any(item => item.code == code))
  }
}

///|
test "validation reports expose stable JSON counts and warning detection" {
  let diagnostics = @moonical.parse_calendar(
      "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nBEGIN:VEVENT\r\nUID:warning@example\r\nDTSTART;TZID=Unknown/Zone:20260101T090000\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n",
    )
    .unwrap()
    .validate()
  assert_false(@moonical.diagnostics_have_errors(diagnostics))
  assert_true(@moonical.diagnostics_have_warnings(diagnostics))
  let report = @moonical.diagnostics_to_json_string(diagnostics)
  assert_true(report.contains("\"valid\": true"))
  assert_true(report.contains("\"warning_count\": 1"))
  assert_true(report.contains("\"UNKNOWN_TZID\""))
}
