///|
test "parser enforces physical-line and unfolded-line limits" {
  let line_limits : @moonical.ParseLimits = {
    max_unfolded_line: 65536,
    max_lines: 2,
    max_depth: 32,
    max_properties: 200000,
  }
  guard @moonical.unfold_lines("ONE\r\nTWO\r\nTHREE", limits=line_limits)
    is Err(line_error) else {
    fail("expected physical-line limit error")
  }
  assert_eq(line_error.code, "LIMIT_LINES")

  let length_limits : @moonical.ParseLimits = {
    max_unfolded_line: 12,
    max_lines: 100,
    max_depth: 32,
    max_properties: 200000,
  }
  guard @moonical.unfold_lines("SUMMARY:too-long", limits=length_limits)
    is Err(length_error) else {
    fail("expected unfolded-line limit error")
  }
  assert_eq(length_error.code, "LIMIT_LINE")
}

///|
test "parser enforces component-depth and property-count limits" {
  let depth_limits : @moonical.ParseLimits = {
    max_unfolded_line: 65536,
    max_lines: 100,
    max_depth: 1,
    max_properties: 100,
  }
  let nested = "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
  guard @moonical.parse_calendar(nested, limits=depth_limits)
    is Err(depth_error) else {
    fail("expected component-depth limit error")
  }
  assert_eq(depth_error.code, "LIMIT_DEPTH")

  let property_limits : @moonical.ParseLimits = {
    max_unfolded_line: 65536,
    max_lines: 100,
    max_depth: 32,
    max_properties: 1,
  }
  let properties = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nEND:VCALENDAR\r\n"
  guard @moonical.parse_calendar(properties, limits=property_limits)
    is Err(property_error) else {
    fail("expected property-count limit error")
  }
  assert_eq(property_error.code, "LIMIT_PROPERTIES")
}

///|
test "recurrence expansion enforces output and scan bounds" {
  let rule = @moonical.parse_rrule("FREQ=YEARLY").unwrap()
  let start = @moonical.DateTime::parse("20200101T090000Z").unwrap()
  let from = @moonical.DateTime::parse("20300101T000000Z").unwrap()
  let until = @moonical.DateTime::parse("20310101T000000Z").unwrap()

  let output_limits : @moonical.ExpansionLimits = {
    max_occurrences: 2,
    max_periods: 100,
  }
  guard rule.between(start, from, until, limit=3, limits=output_limits)
    is Err(output_error) else {
    fail("expected occurrence output limit error")
  }
  assert_eq(output_error.code, "BAD_LIMIT")

  let scan_limits : @moonical.ExpansionLimits = {
    max_occurrences: 10,
    max_periods: 2,
  }
  guard rule.between(start, from, until, limit=10, limits=scan_limits)
    is Err(scan_error) else {
    fail("expected recurrence scan limit error")
  }
  assert_eq(scan_error.code, "PERIOD_LIMIT")
}

///|
test "generic model roundtrips unsupported components and extension data" {
  let source = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Example//EN\r\nX-WR-CALNAME:Team\r\nBEGIN:VTODO\r\nUID:task@example\r\nDUE;VALUE=DATE:20260831\r\nX-MOONICAL-OWNER;X-ID=42:Alice\r\nEND:VTODO\r\nEND:VCALENDAR\r\n"
  let calendar = @moonical.parse_calendar(source).unwrap()
  let tasks = calendar.root.children("VTODO")
  assert_eq(tasks.length(), 1)
  assert_eq(
    tasks[0].first("X-MOONICAL-OWNER").unwrap().parameter("X-ID"),
    Some(["42"]),
  )
  let reparsed = @moonical.parse_calendar(calendar.to_ical()).unwrap()
  assert_eq(reparsed, calendar)
}
