///|
/// A calendar date in the proleptic Gregorian calendar.
pub(all) struct Date {
  year : Int
  month : Int
  day : Int
} derive(Eq, Compare, Debug)

///|
/// A wall-clock time without a timezone.
pub(all) struct Time {
  hour : Int
  minute : Int
  second : Int
} derive(Eq, Compare, Debug)

///|
/// RFC 5545 distinguishes UTC values, floating local values, and local values
/// associated with a TZID. `offset_seconds` is deliberately explicit: MoonIcal
/// does not silently consult the host timezone database.
pub(all) enum TimeZone {
  Utc
  Floating
  FixedOffset(Int)
  Tzid(String)
} derive(Eq, Debug)

///|
/// A date-time plus its RFC 5545 timezone interpretation.
pub(all) struct DateTime {
  date : Date
  time : Time
  zone : TimeZone
} derive(Eq, Debug)

///|
/// An RFC 5545 UTC-OFFSET value, stored as seconds east of UTC.
pub(all) struct UtcOffset {
  seconds : Int
} derive(Eq, Compare, Debug)

///|
pub fn is_leap_year(year : Int) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
pub fn days_in_month(year : Int, month : Int) -> Int {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
pub fn Date::is_valid(self : Date) -> Bool {
  self.year >= 1 &&
  self.year <= 9999 &&
  self.month >= 1 &&
  self.month <= 12 &&
  self.day >= 1 &&
  self.day <= days_in_month(self.year, self.month)
}

///|
pub fn Time::is_valid(self : Time) -> Bool {
  self.hour >= 0 &&
  self.hour <= 23 &&
  self.minute >= 0 &&
  self.minute <= 59 &&
  self.second >= 0 &&
  self.second <= 60
}

///|
fn parse_digits(text : String, start : Int, len : Int) -> Result[Int, String] {
  if start < 0 || len <= 0 || start + len > text.length() {
    return Err("numeric field is truncated")
  }
  let mut value = 0
  for i in start..<(start + len) {
    let code = text.unsafe_get(i).to_int()
    if code < '0'.to_int() || code > '9'.to_int() {
      return Err("expected an ASCII digit at column \{i + 1}")
    }
    value = value * 10 + code - '0'.to_int()
  }
  Ok(value)
}

///|
/// Parse UTC-OFFSET (`+HHMM`, `-HHMM`, or the optional-seconds form). RFC 5545
/// forbids the ambiguous negative-zero representation.
pub fn UtcOffset::parse_ical(text : String) -> Result[UtcOffset, String] {
  if text.length() != 5 && text.length() != 7 {
    return Err("UTC-OFFSET must use +HHMM, -HHMM, +HHMMSS, or -HHMMSS")
  }
  let sign = match text.unsafe_get(0) {
    '+' => 1
    '-' => -1
    _ => return Err("UTC-OFFSET must begin with + or -")
  }
  match
    (
      parse_digits(text, 1, 2),
      parse_digits(text, 3, 2),
      if text.length() == 7 {
        parse_digits(text, 5, 2)
      } else {
        Ok(0)
      },
    ) {
    (Ok(hour), Ok(minute), Ok(second)) => {
      if hour > 23 || minute > 59 || second > 59 {
        return Err("UTC-OFFSET contains an out-of-range field")
      }
      let magnitude = hour * 3600 + minute * 60 + second
      if sign < 0 && magnitude == 0 {
        return Err("RFC 5545 forbids a negative zero UTC-OFFSET")
      }
      Ok({ seconds: sign * magnitude })
    }
    (Err(error), _, _) | (_, Err(error), _) | (_, _, Err(error)) => Err(error)
  }
}

///|
/// Serialize a UTC offset. Seconds are emitted only when non-zero.
pub fn UtcOffset::to_ical(self : UtcOffset) -> String {
  let negative = self.seconds < 0
  let magnitude = if negative { -self.seconds } else { self.seconds }
  let hour = magnitude / 3600
  let minute = magnitude % 3600 / 60
  let second = magnitude % 60
  let suffix = if second == 0 { "" } else { two(second) }
  let prefix = if negative { "-" } else { "+" }
  "\{prefix}\{two(hour)}\{two(minute)}\{suffix}"
}

///|
pub fn UtcOffset::to_timezone(self : UtcOffset) -> TimeZone {
  FixedOffset(self.seconds)
}

///|
/// Parse an RFC 5545 DATE value (`YYYYMMDD`).
pub fn Date::parse_ical(text : String) -> Result[Date, String] {
  if text.length() != 8 {
    return Err("DATE must contain exactly 8 digits")
  }
  match
    (
      parse_digits(text, 0, 4),
      parse_digits(text, 4, 2),
      parse_digits(text, 6, 2),
    ) {
    (Ok(year), Ok(month), Ok(day)) => {
      let date : Date = { year, month, day }
      if date.is_valid() {
        Ok(date)
      } else {
        Err("DATE is outside the Gregorian calendar range")
      }
    }
    (Err(e), _, _) | (_, Err(e), _) | (_, _, Err(e)) => Err(e)
  }
}

///|
/// Parse RFC 5545 basic DATE-TIME. Extended ISO separators are accepted by the
/// CLI as a convenience but canonical serialization always uses basic form.
pub fn DateTime::parse(text : String) -> Result[DateTime, String] {
  let normalized = text
    .replace_all(old="-", new="")
    .replace_all(old=":", new="")
  let utc = normalized.has_suffix("Z")
  let body = if utc {
    normalized[:normalized.length() - 1].to_owned()
  } else {
    normalized
  }
  if body.length() != 15 || body.unsafe_get(8) != 'T' {
    return Err("DATE-TIME must use YYYYMMDDTHHMMSS with optional Z")
  }
  match
    (
      Date::parse_ical(body[:8].to_owned()),
      parse_digits(body, 9, 2),
      parse_digits(body, 11, 2),
      parse_digits(body, 13, 2),
    ) {
    (Ok(date), Ok(hour), Ok(minute), Ok(second)) => {
      let time : Time = { hour, minute, second }
      if time.is_valid() {
        Ok({ date, time, zone: if utc { Utc } else { Floating } })
      } else {
        Err("DATE-TIME contains an invalid wall-clock time")
      }
    }
    (Err(e), _, _, _)
    | (_, Err(e), _, _)
    | (_, _, Err(e), _)
    | (_, _, _, Err(e)) => Err(e)
  }
}

///|
fn two(n : Int) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    n.to_string()
  }
}

///|
pub fn Date::to_ical(self : Date) -> String {
  let y = if self.year < 10 {
    "000\{self.year}"
  } else if self.year < 100 {
    "00\{self.year}"
  } else if self.year < 1000 {
    "0\{self.year}"
  } else {
    self.year.to_string()
  }
  "\{y}\{two(self.month)}\{two(self.day)}"
}

///|
pub fn DateTime::to_ical(self : DateTime) -> String {
  let suffix = if self.zone is Utc { "Z" } else { "" }
  "\{self.date.to_ical()}T\{two(self.time.hour)}\{two(self.time.minute)}\{two(self.time.second)}\{suffix}"
}

///|
/// Days since 1970-01-01. This is Howard Hinnant's public-domain civil-date
/// algorithm adapted to MoonBit.
pub fn Date::to_day_number(self : Date) -> Int64 {
  let y = self.year - (if self.month <= 2 { 1 } else { 0 })
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = self.month + (if self.month > 2 { -3 } else { 9 })
  let doy = (153 * mp + 2) / 5 + self.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  (era * 146097 + doe - 719468).to_int64()
}

///|
pub fn Date::from_day_number(days : Int64) -> Date {
  let z = (days + 719468L).to_int()
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let mut year = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month = mp + (if mp < 10 { 3 } else { -9 })
  year += if month <= 2 { 1 } else { 0 }
  { year, month, day }
}

///|
pub fn DateTime::to_unix_seconds(self : DateTime) -> Int64 {
  let offset = match self.zone {
    FixedOffset(seconds) => seconds
    _ => 0
  }
  self.date.to_day_number() * 86400L +
  (self.time.hour * 3600 + self.time.minute * 60 + self.time.second - offset).to_int64()
}

///|
pub fn DateTime::from_unix_seconds(
  seconds : Int64,
  zone? : TimeZone = Utc,
) -> DateTime {
  let offset = match zone {
    FixedOffset(value) => value
    _ => 0
  }
  let adjusted = seconds + offset.to_int64()
  let mut days = adjusted / 86400L
  let mut rem = adjusted % 86400L
  if rem < 0L {
    rem += 86400L
    days -= 1L
  }
  let second_of_day = rem.to_int()
  {
    date: Date::from_day_number(days),
    time: {
      hour: second_of_day / 3600,
      minute: second_of_day % 3600 / 60,
      second: second_of_day % 60,
    },
    zone,
  }
}

///|
pub fn DateTime::add_seconds(self : DateTime, seconds : Int64) -> DateTime {
  DateTime::from_unix_seconds(self.to_unix_seconds() + seconds, zone=self.zone)
}

///|
pub fn DateTime::compare(self : DateTime, other : DateTime) -> Int {
  self.to_unix_seconds().compare(other.to_unix_seconds())
}

///|
pub fn Date::weekday(self : Date) -> Int {
  // Monday=1 ... Sunday=7. 1970-01-01 was Thursday.
  let mut value = ((self.to_day_number() + 3L) % 7L).to_int()
  if value < 0 {
    value += 7
  }
  value + 1
}

///|
pub fn Date::day_of_year(self : Date) -> Int {
  (self.to_day_number() -
  Date::{ year: self.year, month: 1, day: 1 }.to_day_number()).to_int() +
  1
}

///|
pub fn Date::add_days(self : Date, days : Int) -> Date {
  Date::from_day_number(self.to_day_number() + days.to_int64())
}
