///|
fn parameter_needs_quotes(value : String) -> Bool {
  value == "" ||
  value.contains_char(':') ||
  value.contains_char(';') ||
  value.contains_char(',') ||
  value.has_prefix(" ") ||
  value.has_suffix(" ")
}

///|
fn write_parameter_value(builder : StringBuilder, value : String) -> Unit {
  if parameter_needs_quotes(value) {
    builder.write_char('"')
    for ch in value {
      if ch == '"' || ch == '\\' {
        builder.write_char('\\')
      }
      builder.write_char(ch)
    }
    builder.write_char('"')
  } else {
    builder.write_string(value)
  }
}

///|
pub fn Property::to_content_line(self : Property) -> String {
  let builder = StringBuilder()
  builder.write_string(self.name)
  for parameter in self.params {
    builder.write_char(';')
    builder.write_string(parameter.name)
    builder.write_char('=')
    for index, value in parameter.values {
      if index > 0 {
        builder.write_char(',')
      }
      write_parameter_value(builder, value)
    }
  }
  builder.write_char(':')
  builder.write_string(self.value)
  builder.to_string()
}

///|
fn utf8_width(ch : Char) -> Int {
  let code = ch.to_int()
  if code <= 0x7f {
    1
  } else if code <= 0x7ff {
    2
  } else if code <= 0xffff {
    3
  } else {
    4
  }
}

///|
/// Fold a content line at the RFC 5545 75-octet boundary without splitting a
/// Unicode scalar value. Continuation whitespace counts toward the new line.
pub fn fold_content_line(line : String, width? : Int = 75) -> String {
  if width < 2 {
    return line
  }
  let builder = StringBuilder()
  let mut column = 0
  for ch in line {
    let bytes = utf8_width(ch)
    if column > 0 && column + bytes > width {
      builder.write_string("\r\n ")
      column = 1
    }
    builder.write_char(ch)
    column += bytes
  }
  builder.to_string()
}

///|
fn write_component(
  builder : StringBuilder,
  component : Component,
  fold_width : Int,
) -> Unit {
  builder.write_string("BEGIN:\{component.name}\r\n")
  for property in component.properties {
    builder.write_string(
      fold_content_line(property.to_content_line(), width=fold_width),
    )
    builder.write_string("\r\n")
  }
  for child in component.components {
    write_component(builder, child, fold_width)
  }
  builder.write_string("END:\{component.name}\r\n")
}

///|
/// Serialize a calendar using CRLF and deterministic property order.
pub fn Calendar::to_ical(self : Calendar, fold_width? : Int = 75) -> String {
  let builder = StringBuilder()
  write_component(builder, self.root, fold_width)
  builder.to_string()
}

///|
/// Return a canonical copy with properties and child components sorted by name.
/// Repeated properties with the same name retain their original relative order.
pub fn Component::canonicalized(self : Component) -> Component {
  let result = Component::new(self.name)
  let indexed = self.properties.mapi((index, property) => (index, property))
  indexed.sort_by((left, right) => {
    let by_name = left.1.name.compare(right.1.name)
    if by_name == 0 {
      left.0.compare(right.0)
    } else {
      by_name
    }
  })
  for pair in indexed {
    result.properties.push(pair.1)
  }
  let children = self.components.mapi((index, component) => {
    (index, component.canonicalized())
  })
  children.sort_by((left, right) => {
    let by_name = left.1.name.compare(right.1.name)
    if by_name == 0 {
      left.0.compare(right.0)
    } else {
      by_name
    }
  })
  for pair in children {
    result.components.push(pair.1)
  }
  result
}
