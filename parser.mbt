///|
/// Parse a complete iCalendar stream into a generic, loss-preserving component
/// tree. Names are normalized to ASCII uppercase; property values are retained
/// verbatim so callers can apply the correct RFC value type.
pub fn parse_calendar(
  input : String,
  limits? : ParseLimits = ParseLimits::default(),
) -> Result[Calendar, ParseError] {
  let unfolded = match unfold_lines(input, limits~) {
    Ok(lines) => lines
    Err(error) => return Err(error)
  }
  let stack : Array[Component] = []
  let mut root : Component? = None
  let mut property_count = 0
  for pair in unfolded {
    let (line_number, raw) = pair
    if raw == "" {
      continue
    }
    let property = match parse_content_line(raw, line_number~) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
    if property.name == "BEGIN" {
      if property.params.length() > 0 || property.value == "" {
        return Err(
          parse_error(
            "BAD_BEGIN", "BEGIN must contain only a component name", line_number,
          ),
        )
      }
      if stack.length() >= limits.max_depth {
        return Err(
          parse_error(
            "LIMIT_DEPTH", "component nesting is too deep", line_number,
          ),
        )
      }
      let component = Component::new(property.value)
      if stack.length() == 0 {
        if root is Some(_) {
          return Err(
            parse_error(
              "MULTIPLE_ROOTS", "calendar stream has multiple root components", line_number,
            ),
          )
        }
        root = Some(component)
      } else {
        stack[stack.length() - 1].add_component(component)
      }
      stack.push(component)
    } else if property.name == "END" {
      if stack.length() == 0 {
        return Err(
          parse_error("ORPHAN_END", "END has no matching BEGIN", line_number),
        )
      }
      let current = stack[stack.length() - 1]
      if current.name != ascii_upper(property.value) {
        return Err(
          parse_error(
            "MISMATCHED_END",
            "expected END:\{current.name} but found END:\{ascii_upper(property.value)}",
            line_number,
          ),
        )
      }
      ignore(stack.pop())
    } else {
      if stack.length() == 0 {
        return Err(
          parse_error(
            "PROPERTY_OUTSIDE", "property appears outside a component", line_number,
          ),
        )
      }
      property_count += 1
      if property_count > limits.max_properties {
        return Err(
          parse_error(
            "LIMIT_PROPERTIES", "calendar contains too many properties", line_number,
          ),
        )
      }
      stack[stack.length() - 1].add_property(property)
    }
  }
  if stack.length() > 0 {
    let current = stack[stack.length() - 1]
    return Err(
      parse_error(
        "UNCLOSED_COMPONENT",
        "component \{current.name} is not closed",
        unfolded.length(),
      ),
    )
  }
  match root {
    Some(component) if component.name == "VCALENDAR" => Ok({ root: component })
    Some(component) =>
      Err(
        parse_error(
          "BAD_ROOT",
          "root component must be VCALENDAR, found \{component.name}",
          1,
        ),
      )
    None => Err(parse_error("EMPTY_INPUT", "calendar stream is empty", 1))
  }
}

///|
/// Parse a single VEVENT by wrapping it in the required VCALENDAR envelope.
pub fn parse_event(input : String) -> Result[Component, ParseError] {
  let wrapped = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//MoonIcal//EN\r\n" +
    input +
    "\r\nEND:VCALENDAR\r\n"
  match parse_calendar(wrapped) {
    Ok(calendar) =>
      match calendar.root.children("VEVENT") {
        [event] => Ok(event)
        _ =>
          Err(
            parse_error(
              "EVENT_COUNT", "input must contain exactly one VEVENT", 1,
            ),
          )
      }
    Err(error) => Err(error)
  }
}
