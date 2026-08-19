///|
/// Resource limits prevent hostile calendars from forcing unbounded work.
pub(all) struct ParseLimits {
  max_unfolded_line : Int
  max_lines : Int
  max_depth : Int
  max_properties : Int
} derive(Eq, Debug)

///|
pub fn ParseLimits::default() -> ParseLimits {
  {
    max_unfolded_line: 65536,
    max_lines: 100000,
    max_depth: 32,
    max_properties: 200000,
  }
}

///|
pub(all) struct ParseError {
  code : String
  message : String
  line : Int
  column : Int
} derive(Eq, Debug)

///|
fn parse_error(
  code : String,
  message : String,
  line : Int,
  column? : Int = 1,
) -> ParseError {
  { code, message, line, column }
}

///|
fn physical_lines(input : String) -> Array[String] {
  let normalized = input
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  normalized.split("\n").map(v => v.to_owned()).to_array()
}

///|
pub fn unfold_lines(
  input : String,
  limits? : ParseLimits = ParseLimits::default(),
) -> Result[Array[(Int, String)], ParseError] {
  let lines = physical_lines(input)
  if lines.length() > limits.max_lines {
    return Err(
      parse_error(
        "LIMIT_LINES",
        "calendar exceeds the configured physical-line limit",
        limits.max_lines,
      ),
    )
  }
  let result : Array[(Int, String)] = []
  for index, line in lines {
    if line == "" && index == lines.length() - 1 {
      continue
    }
    if line.has_prefix(" ") || line.has_prefix("\t") {
      if result.length() == 0 {
        return Err(
          parse_error(
            "ORPHAN_FOLD",
            "a folded line has no preceding content line",
            index + 1,
          ),
        )
      }
      let previous = result[result.length() - 1]
      let joined = previous.1 + line[1:].to_owned()
      if joined.length() > limits.max_unfolded_line {
        return Err(
          parse_error(
            "LIMIT_LINE",
            "unfolded content line is too long",
            previous.0,
          ),
        )
      }
      result[result.length() - 1] = (previous.0, joined)
    } else {
      if line.length() > limits.max_unfolded_line {
        return Err(
          parse_error("LIMIT_LINE", "content line is too long", index + 1),
        )
      }
      result.push((index + 1, line))
    }
  }
  Ok(result)
}

///|
fn split_unquoted(text : String, separator : Char) -> Array[String] {
  let parts : Array[String] = []
  let current = StringBuilder()
  let mut quoted = false
  let mut escaped = false
  for ch in text {
    if escaped {
      current.write_char(ch)
      escaped = false
    } else if ch == '\\' {
      current.write_char(ch)
      escaped = true
    } else if ch == '"' {
      current.write_char(ch)
      quoted = !quoted
    } else if ch == separator && !quoted {
      parts.push(current.to_string())
      current.reset()
    } else {
      current.write_char(ch)
    }
  }
  parts.push(current.to_string())
  parts
}

///|
fn find_value_separator(line : String) -> Int? {
  let mut quoted = false
  let mut escaped = false
  for i in 0..<line.length() {
    let ch = line.unsafe_get(i)
    if escaped {
      escaped = false
    } else if ch == '\\' {
      escaped = true
    } else if ch == '"' {
      quoted = !quoted
    } else if ch == ':' && !quoted {
      return Some(i)
    }
  }
  None
}

///|
fn unquote_param(value : String) -> String {
  if value.length() >= 2 && value.has_prefix("\"") && value.has_suffix("\"") {
    value[1:value.length() - 1].to_owned()
  } else {
    value
  }
}

///|
/// Decode RFC 6868 caret escapes used inside parameter values. Unknown or
/// trailing caret sequences are retained verbatim for loss-tolerant parsing.
pub fn unescape_parameter_value(value : String) -> String {
  let result = StringBuilder()
  let mut caret = false
  for ch in value {
    if caret {
      if ch == 'n' || ch == 'N' {
        result.write_char('\n')
      } else if ch == '^' {
        result.write_char('^')
      } else if ch == '\'' {
        result.write_char('"')
      } else {
        result.write_char('^')
        result.write_char(ch)
      }
      caret = false
    } else if ch == '^' {
      caret = true
    } else {
      result.write_char(ch)
    }
  }
  if caret {
    result.write_char('^')
  }
  result.to_string()
}

///|
/// Encode a parameter value according to RFC 6868.
pub fn escape_parameter_value(value : String) -> String {
  let result = StringBuilder()
  for ch in value {
    if ch == '^' {
      result.write_string("^^")
    } else if ch == '\n' || ch == '\r' {
      result.write_string("^n")
    } else if ch == '"' {
      result.write_string("^'")
    } else {
      result.write_char(ch)
    }
  }
  result.to_string()
}

///|
pub fn parse_content_line(
  line : String,
  line_number? : Int = 1,
) -> Result[Property, ParseError] {
  guard find_value_separator(line) is Some(colon) else {
    return Err(
      parse_error(
        "MISSING_COLON", "content line has no value separator", line_number,
      ),
    )
  }
  let head = line[:colon].to_owned()
  let value = line[colon + 1:].to_owned()
  let parts = split_unquoted(head, ';')
  if parts.length() == 0 || parts[0] == "" {
    return Err(
      parse_error("MISSING_NAME", "property name is empty", line_number),
    )
  }
  let params : Array[Parameter] = []
  for i in 1..<parts.length() {
    guard parts[i].split_once("=") is Some((name, raw)) else {
      return Err(
        parse_error("BAD_PARAMETER", "parameter must contain '='", line_number),
      )
    }
    if name.length() == 0 {
      return Err(
        parse_error("BAD_PARAMETER", "parameter name is empty", line_number),
      )
    }
    let values = split_unquoted(raw.to_owned(), ',')
      .map(unquote_param)
      .map(unescape_parameter_value)
    params.push({ name: ascii_upper(name.to_owned()), values })
  }
  Ok({ name: ascii_upper(parts[0]), params, value, line: line_number })
}

///|
pub fn unescape_text(text : String) -> String {
  let result = StringBuilder()
  let mut escaped = false
  for ch in text {
    if escaped {
      match ch {
        'n' | 'N' => result.write_char('\n')
        '\\' => result.write_char('\\')
        ',' => result.write_char(',')
        ';' => result.write_char(';')
        _ => {
          result.write_char('\\')
          result.write_char(ch)
        }
      }
      escaped = false
    } else if ch == '\\' {
      escaped = true
    } else {
      result.write_char(ch)
    }
  }
  if escaped {
    result.write_char('\\')
  }
  result.to_string()
}

///|
pub fn escape_text(text : String) -> String {
  let result = StringBuilder()
  for ch in text {
    match ch {
      '\\' => result.write_string("\\\\")
      '\n' | '\r' => result.write_string("\\n")
      ',' => result.write_string("\\,")
      ';' => result.write_string("\\;")
      _ => result.write_char(ch)
    }
  }
  result.to_string()
}
