///|
/// Parse an RFC 5545 duration and return signed seconds. Calendar-aware months
/// and years are intentionally absent from the RFC duration grammar.
pub fn parse_duration(text : String) -> Result[Int64, String] {
  if text == "" {
    return Err("duration is empty")
  }
  let mut index = 0
  let mut sign = 1L
  if text.has_prefix("-") {
    sign = -1L
    index = 1
  } else if text.has_prefix("+") {
    index = 1
  }
  if index >= text.length() || text.unsafe_get(index) != 'P' {
    return Err("duration must begin with P")
  }
  index += 1
  let mut in_time = false
  let mut seen = false
  let mut total = 0L
  while index < text.length() {
    if text.unsafe_get(index) == 'T' {
      if in_time {
        return Err("duration contains T more than once")
      }
      in_time = true
      index += 1
      continue
    }
    let start = index
    while index < text.length() &&
          text.unsafe_get(index) >= '0' &&
          text.unsafe_get(index) <= '9' {
      index += 1
    }
    if start == index || index >= text.length() {
      return Err("duration number has no designator")
    }
    let number = match parse_int(text[start:index].to_owned()) {
      Ok(n) => n.to_int64()
      Err(e) => return Err(e)
    }
    let designator = text.unsafe_get(index)
    index += 1
    let multiplier = match designator {
      'W' if !in_time => 604800L
      'D' if !in_time => 86400L
      'H' if in_time => 3600L
      'M' if in_time => 60L
      'S' if in_time => 1L
      _ => return Err("duration contains an invalid or misplaced designator")
    }
    total += number * multiplier
    seen = true
  }
  if !seen {
    Err("duration contains no value")
  } else {
    Ok(total * sign)
  }
}

///|
pub fn format_duration(seconds : Int64) -> String {
  let negative = seconds < 0L
  let mut remaining = if negative { -seconds } else { seconds }
  let days = remaining / 86400L
  remaining %= 86400L
  let hours = remaining / 3600L
  remaining %= 3600L
  let minutes = remaining / 60L
  let secs = remaining % 60L
  let builder = StringBuilder()
  if negative {
    builder.write_char('-')
  }
  builder.write_char('P')
  if days > 0L {
    builder.write_string("\{days}D")
  }
  if hours > 0L || minutes > 0L || secs > 0L || days == 0L {
    builder.write_char('T')
    if hours > 0L {
      builder.write_string("\{hours}H")
    }
    if minutes > 0L {
      builder.write_string("\{minutes}M")
    }
    if secs > 0L || (hours == 0L && minutes == 0L) {
      builder.write_string("\{secs}S")
    }
  }
  builder.to_string()
}

///|
/// A closed-open period. RFC 5545 permits the second half of PERIOD to be
/// either an explicit end DATE-TIME or a positive DURATION.
pub(all) struct Period {
  start : DateTime
  finish : DateTime
} derive(Eq, Debug)

///|
pub fn Period::parse(text : String) -> Result[Period, String] {
  guard text.split_once("/") is Some((left, right)) else {
    return Err("PERIOD must contain start/end or start/duration")
  }
  let start = match DateTime::parse(left.to_owned()) {
    Ok(value) => value
    Err(error) => return Err("invalid PERIOD start: \{error}")
  }
  let finish = if right.has_prefix("P") || right.has_prefix("+P") {
    match parse_duration(right.to_owned()) {
      Ok(duration) if duration > 0L => start.add_seconds(duration)
      Ok(_) => return Err("PERIOD duration must be positive")
      Err(error) => return Err("invalid PERIOD duration: \{error}")
    }
  } else {
    match DateTime::parse(right.to_owned()) {
      Ok(value) => value
      Err(error) => return Err("invalid PERIOD end: \{error}")
    }
  }
  if finish.compare(start) <= 0 {
    Err("PERIOD end must be later than its start")
  } else {
    Ok({ start, finish })
  }
}

///|
pub fn Period::to_ical(self : Period) -> String {
  "\{self.start.to_ical()}/\{self.finish.to_ical()}"
}

///|
pub fn Period::duration(self : Period) -> Int64 {
  self.finish.to_unix_seconds() - self.start.to_unix_seconds()
}

///|
pub fn Period::overlaps(self : Period, other : Period) -> Bool {
  self.start.compare(other.finish) < 0 && other.start.compare(self.finish) < 0
}

///|
pub fn Period::intersection(self : Period, other : Period) -> Period? {
  if !self.overlaps(other) {
    return None
  }
  Some({
    start: if self.start.compare(other.start) >= 0 {
      self.start
    } else {
      other.start
    },
    finish: if self.finish.compare(other.finish) <= 0 {
      self.finish
    } else {
      other.finish
    },
  })
}

///|
pub fn parse_period_list(text : String) -> Result[Array[Period], String] {
  let output : Array[Period] = []
  for value in text.split(",") {
    match Period::parse(value.to_owned()) {
      Ok(period) => output.push(period)
      Err(error) => return Err(error)
    }
  }
  Ok(output)
}

///|
fn property_datetime(property : Property) -> Result[DateTime, String] {
  if (
      property.parameter("VALUE") is Some(values) &&
      values.any(value => ascii_upper(value) == "DATE")
    ) ||
    property.value.length() == 8 {
    return Date::parse_ical(property.value).map(date => DateTime::{
      date,
      time: { hour: 0, minute: 0, second: 0 },
      zone: Floating,
    })
  }
  DateTime::parse(property.value).map(datetime => {
    match property.parameter("TZID") {
      Some([tzid, ..]) =>
        DateTime::{ date: datetime.date, time: datetime.time, zone: Tzid(tzid) }
      _ => datetime
    }
  })
}

///|
fn event_duration(event : Component, start : DateTime) -> Result[Int64, String] {
  match (event.first("DTEND"), event.first("DURATION")) {
    (Some(_), Some(_)) => Err("VEVENT cannot contain both DTEND and DURATION")
    (Some(property), None) =>
      property_datetime(property).map(finish => {
        finish.to_unix_seconds() - start.to_unix_seconds()
      })
    (None, Some(property)) => parse_duration(property.value)
    (None, None) => {
      let all_day = event
        .first("DTSTART")
        .map(p => p.value.length() == 8)
        .unwrap_or(false)
      Ok(if all_day { 86400L } else { 0L })
    }
  }
}

///|
fn property_datetimes(property : Property) -> Result[Array[DateTime], String] {
  let result : Array[DateTime] = []
  for value in property.value.split(",") {
    let copy = Property::{
      name: property.name,
      params: property.params,
      value: value.to_owned(),
      line: property.line,
    }
    match property_datetime(copy) {
      Ok(datetime) => result.push(datetime)
      Err(error) => return Err(error)
    }
  }
  Ok(result)
}

///|
pub(all) struct Occurrence {
  uid : String
  summary : String
  start : DateTime
  finish : DateTime
  source_index : Int
} derive(Eq, Debug)

///|
fn datetime_in(values : Array[DateTime], wanted : DateTime) -> Bool {
  values.any(value => value.compare(wanted) == 0)
}

///|
fn event_is_cancelled(event : Component) -> Bool {
  event
  .first("STATUS")
  .map(property => ascii_upper(property.value) == "CANCELLED")
  .unwrap_or(false)
}

///|
fn event_is_transparent(event : Component) -> Bool {
  event
  .first("TRANSP")
  .map(property => ascii_upper(property.value) == "TRANSPARENT")
  .unwrap_or(false)
}

///|
fn occurrence_intersects(
  start : DateTime,
  duration : Int64,
  from : DateTime,
  until : DateTime,
) -> Bool {
  if duration == 0L {
    start.compare(from) >= 0 && start.compare(until) < 0
  } else {
    start.add_seconds(duration).compare(from) > 0 && start.compare(until) < 0
  }
}

///|
/// Expand VEVENT masters, applying RRULE, RDATE, and EXDATE. Detached
/// RECURRENCE-ID overrides are retained by the parser but not merged in v0.1.
pub fn Calendar::occurrences(
  self : Calendar,
  from : DateTime,
  until : DateTime,
  limit? : Int = 1000,
) -> Result[Array[Occurrence], String] {
  if limit <= 0 {
    return Err("occurrence limit must be positive")
  }
  let output : Array[Occurrence] = []
  for source_index, event in self.root.children("VEVENT") {
    if event.first("RECURRENCE-ID") is Some(_) || event_is_cancelled(event) {
      continue
    }
    let start = match event.first("DTSTART") {
      Some(property) =>
        match property_datetime(property) {
          Ok(value) => value
          Err(error) => return Err("invalid DTSTART: \{error}")
        }
      None => return Err("VEVENT is missing DTSTART")
    }
    let duration = match event_duration(event, start) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
    if duration < 0L {
      return Err("VEVENT duration must not be negative")
    }
    let uid = event.first("UID").map(p => p.value).unwrap_or("")
    let summary = event
      .first("SUMMARY")
      .map(p => unescape_text(p.value))
      .unwrap_or("")
    let starts : Array[DateTime] = []
    match event.first("RRULE") {
      Some(property) => {
        let rule = match parse_rrule(property.value) {
          Ok(value) => value
          Err(error) =>
            return Err("invalid RRULE \{error.part}: \{error.message}")
        }
        match rule.between(start, from.add_seconds(-duration), until, limit~) {
          Ok(values) =>
            for value in values {
              starts.push(value)
            }
          Err(error) => return Err("RRULE expansion failed: \{error.message}")
        }
      }
      None =>
        if occurrence_intersects(start, duration, from, until) {
          starts.push(start)
        }
    }
    for property in event.all("RDATE") {
      match property_datetimes(property) {
        Ok(values) =>
          for value in values {
            if value.compare(until) < 0 && !datetime_in(starts, value) {
              starts.push(value)
            }
          }
        Err(error) => return Err("invalid RDATE: \{error}")
      }
    }
    let exclusions : Array[DateTime] = []
    for property in event.all("EXDATE") {
      match property_datetimes(property) {
        Ok(values) =>
          for value in values {
            exclusions.push(value)
          }
        Err(error) => return Err("invalid EXDATE: \{error}")
      }
    }
    for value in starts {
      if datetime_in(exclusions, value) {
        continue
      }
      let finish = value.add_seconds(duration)
      if occurrence_intersects(value, duration, from, until) {
        output.push({ uid, summary, start: value, finish, source_index })
        if output.length() > limit {
          return Err("calendar occurrence limit exceeded")
        }
      }
    }
  }
  output.sort_by((a, b) => {
    let by_start = a.start.compare(b.start)
    if by_start != 0 {
      by_start
    } else {
      a.uid.compare(b.uid)
    }
  })
  Ok(output)
}

///|
pub(all) struct BusyPeriod {
  start : DateTime
  finish : DateTime
} derive(Eq, Debug)

///|
/// Merge overlapping and adjacent event intervals into a free/busy timeline.
pub fn Calendar::busy_periods(
  self : Calendar,
  from : DateTime,
  until : DateTime,
  limit? : Int = 1000,
) -> Result[Array[BusyPeriod], String] {
  let occurrences = match self.occurrences(from, until, limit~) {
    Ok(values) => values
    Err(error) => return Err(error)
  }
  let periods : Array[BusyPeriod] = []
  let events = self.root.children("VEVENT")
  for occurrence in occurrences {
    if occurrence.source_index < events.length() &&
      event_is_transparent(events[occurrence.source_index]) {
      continue
    }
    let start = if occurrence.start.compare(from) < 0 {
      from
    } else {
      occurrence.start
    }
    let finish = if occurrence.finish.compare(until) > 0 {
      until
    } else {
      occurrence.finish
    }
    if finish.compare(start) <= 0 {
      continue
    }
    if periods.length() == 0 {
      periods.push({ start, finish })
    } else {
      let last = periods[periods.length() - 1]
      if start.compare(last.finish) <= 0 {
        if finish.compare(last.finish) > 0 {
          periods[periods.length() - 1] = { start: last.start, finish }
        }
      } else {
        periods.push({ start, finish })
      }
    }
  }
  Ok(periods)
}

///|
pub fn Component::event(
  uid : String,
  start : DateTime,
  summary? : String = "",
  duration_seconds? : Int64 = 0L,
) -> Component {
  let event = Component::new("VEVENT")
  event.add_property(Property::new("UID", uid))
  event.add_property(Property::new("DTSTART", start.to_ical()))
  if summary != "" {
    event.add_property(Property::new("SUMMARY", escape_text(summary)))
  }
  if duration_seconds != 0L {
    event.add_property(
      Property::new("DURATION", format_duration(duration_seconds)),
    )
  }
  event
}
