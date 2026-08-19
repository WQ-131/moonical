///|
pub(all) enum Frequency {
  Secondly
  Minutely
  Hourly
  Daily
  Weekly
  Monthly
  Yearly
} derive(Eq, Debug)

///|
/// Weekday uses RFC numbering Monday=1 through Sunday=7. An ordinal is used by
/// rules such as `1MO` and `-1FR`.
pub(all) struct ByDay {
  ordinal : Int?
  weekday : Int
} derive(Eq, Debug)

///|
pub(all) struct RecurrenceRule {
  freq : Frequency
  interval : Int
  count : Int?
  until : DateTime?
  week_start : Int
  by_second : Array[Int]
  by_minute : Array[Int]
  by_hour : Array[Int]
  by_day : Array[ByDay]
  by_month_day : Array[Int]
  by_year_day : Array[Int]
  by_week_no : Array[Int]
  by_month : Array[Int]
  by_set_pos : Array[Int]
} derive(Eq, Debug)

///|
pub(all) struct RRuleError {
  code : String
  message : String
  part : String
} derive(Eq, Debug)

///|
fn rrule_error(
  code : String,
  message : String,
  part? : String = "",
) -> RRuleError {
  { code, message, part }
}

///|
fn parse_int(text : String) -> Result[Int, String] {
  if text == "" {
    return Err("integer is empty")
  }
  let mut sign = 1
  let mut start = 0
  if text.has_prefix("-") {
    sign = -1
    start = 1
  } else if text.has_prefix("+") {
    start = 1
  }
  if start == text.length() {
    return Err("integer has no digits")
  }
  let mut value = 0
  for i in start..<text.length() {
    let ch = text.unsafe_get(i)
    if ch < '0' || ch > '9' {
      return Err("integer contains a non-digit")
    }
    value = value * 10 + ch.to_int() - '0'.to_int()
  }
  Ok(value * sign)
}

///|
fn weekday_from_name(name : String) -> Int? {
  match ascii_upper(name) {
    "MO" => Some(1)
    "TU" => Some(2)
    "WE" => Some(3)
    "TH" => Some(4)
    "FR" => Some(5)
    "SA" => Some(6)
    "SU" => Some(7)
    _ => None
  }
}

///|
fn weekday_name(day : Int) -> String {
  match day {
    1 => "MO"
    2 => "TU"
    3 => "WE"
    4 => "TH"
    5 => "FR"
    6 => "SA"
    7 => "SU"
    _ => "??"
  }
}

///|
fn parse_by_day(value : String) -> Result[Array[ByDay], RRuleError] {
  let result : Array[ByDay] = []
  for view in value.split(",") {
    let token = view.to_owned()
    if token.length() < 2 {
      return Err(
        rrule_error("BAD_BYDAY", "BYDAY entry is too short", part=token),
      )
    }
    let suffix = token[token.length() - 2:].to_owned()
    guard weekday_from_name(suffix) is Some(weekday) else {
      return Err(
        rrule_error(
          "BAD_BYDAY",
          "BYDAY contains an unknown weekday",
          part=token,
        ),
      )
    }
    let ordinal = if token.length() == 2 {
      None
    } else {
      match parse_int(token[:token.length() - 2].to_owned()) {
        Ok(0) | Err(_) =>
          return Err(
            rrule_error(
              "BAD_BYDAY",
              "BYDAY ordinal must be a non-zero integer",
              part=token,
            ),
          )
        Ok(value) if value < -53 || value > 53 =>
          return Err(
            rrule_error(
              "BAD_BYDAY",
              "BYDAY ordinal is outside -53..53",
              part=token,
            ),
          )
        Ok(value) => Some(value)
      }
    }
    result.push({ ordinal, weekday })
  }
  Ok(result)
}

///|
fn parse_int_list(
  value : String,
  min : Int,
  max : Int,
  allow_zero : Bool,
  key : String,
) -> Result[Array[Int], RRuleError] {
  let result : Array[Int] = []
  for view in value.split(",") {
    let token = view.to_owned()
    match parse_int(token) {
      Ok(number) if number >= min &&
        number <= max &&
        (allow_zero || number != 0) => result.push(number)
      _ =>
        return Err(
          rrule_error(
            "BAD_RANGE",
            "\{key} value must be in \{min}..\{max}\{if allow_zero { "" } else { " excluding zero" }}",
            part=token,
          ),
        )
    }
  }
  Ok(result)
}

///|
pub fn parse_rrule(text : String) -> Result[RecurrenceRule, RRuleError] {
  let mut freq : Frequency? = None
  let mut interval = 1
  let mut count : Int? = None
  let mut until : DateTime? = None
  let mut week_start = 1
  let mut by_second : Array[Int] = []
  let mut by_minute : Array[Int] = []
  let mut by_hour : Array[Int] = []
  let mut by_day : Array[ByDay] = []
  let mut by_month_day : Array[Int] = []
  let mut by_year_day : Array[Int] = []
  let mut by_week_no : Array[Int] = []
  let mut by_month : Array[Int] = []
  let mut by_set_pos : Array[Int] = []
  let seen : Map[String, Bool] = Map([])
  for view in text.split(";") {
    let part = view.to_owned()
    guard part.split_once("=") is Some((raw_key, raw_value)) else {
      return Err(
        rrule_error(
          "MISSING_EQUALS",
          "recurrence part must be NAME=VALUE",
          part~,
        ),
      )
    }
    let key = ascii_upper(raw_key.to_owned())
    let value = ascii_upper(raw_value.to_owned())
    if value == "" {
      return Err(
        rrule_error("EMPTY_VALUE", "recurrence part has an empty value", part~),
      )
    }
    if seen.contains(key) {
      return Err(
        rrule_error(
          "DUPLICATE_PART",
          "recurrence part appears more than once",
          part=key,
        ),
      )
    }
    seen[key] = true
    match key {
      "FREQ" =>
        freq = match value {
          "SECONDLY" => Some(Secondly)
          "MINUTELY" => Some(Minutely)
          "HOURLY" => Some(Hourly)
          "DAILY" => Some(Daily)
          "WEEKLY" => Some(Weekly)
          "MONTHLY" => Some(Monthly)
          "YEARLY" => Some(Yearly)
          _ =>
            return Err(
              rrule_error("BAD_FREQ", "unsupported FREQ value", part=value),
            )
        }
      "INTERVAL" =>
        match parse_int(value) {
          Ok(n) if n > 0 => interval = n
          _ =>
            return Err(
              rrule_error(
                "BAD_INTERVAL",
                "INTERVAL must be a positive integer",
                part=value,
              ),
            )
        }
      "COUNT" =>
        match parse_int(value) {
          Ok(n) if n > 0 => count = Some(n)
          _ =>
            return Err(
              rrule_error(
                "BAD_COUNT",
                "COUNT must be a positive integer",
                part=value,
              ),
            )
        }
      "UNTIL" => {
        let parsed = if value.length() == 8 {
          Date::parse_ical(value).map(date => DateTime::{
            date,
            time: { hour: 23, minute: 59, second: 59 },
            zone: Floating,
          })
        } else {
          DateTime::parse(value)
        }
        until = match parsed {
          Ok(dt) => Some(dt)
          Err(message) =>
            return Err(rrule_error("BAD_UNTIL", message, part=value))
        }
      }
      "WKST" =>
        match weekday_from_name(value) {
          Some(day) => week_start = day
          None =>
            return Err(
              rrule_error("BAD_WKST", "WKST must be a weekday name", part=value),
            )
        }
      "BYSECOND" =>
        match parse_int_list(value, 0, 60, true, key) {
          Ok(xs) => by_second = xs
          Err(e) => return Err(e)
        }
      "BYMINUTE" =>
        match parse_int_list(value, 0, 59, true, key) {
          Ok(xs) => by_minute = xs
          Err(e) => return Err(e)
        }
      "BYHOUR" =>
        match parse_int_list(value, 0, 23, true, key) {
          Ok(xs) => by_hour = xs
          Err(e) => return Err(e)
        }
      "BYDAY" =>
        match parse_by_day(value) {
          Ok(xs) => by_day = xs
          Err(e) => return Err(e)
        }
      "BYMONTHDAY" =>
        match parse_int_list(value, -31, 31, false, key) {
          Ok(xs) => by_month_day = xs
          Err(e) => return Err(e)
        }
      "BYYEARDAY" =>
        match parse_int_list(value, -366, 366, false, key) {
          Ok(xs) => by_year_day = xs
          Err(e) => return Err(e)
        }
      "BYWEEKNO" =>
        match parse_int_list(value, -53, 53, false, key) {
          Ok(xs) => by_week_no = xs
          Err(e) => return Err(e)
        }
      "BYMONTH" =>
        match parse_int_list(value, 1, 12, true, key) {
          Ok(xs) => by_month = xs
          Err(e) => return Err(e)
        }
      "BYSETPOS" =>
        match parse_int_list(value, -366, 366, false, key) {
          Ok(xs) => by_set_pos = xs
          Err(e) => return Err(e)
        }
      _ =>
        return Err(
          rrule_error("UNKNOWN_PART", "unknown recurrence rule part", part=key),
        )
    }
  }
  if count is Some(_) && until is Some(_) {
    return Err(
      rrule_error("COUNT_UNTIL", "COUNT and UNTIL cannot appear together"),
    )
  }
  match freq {
    None => Err(rrule_error("MISSING_FREQ", "FREQ is required"))
    Some(freq) => {
      if by_week_no.length() > 0 && !(freq is Yearly) {
        return Err(
          rrule_error("BAD_COMBINATION", "BYWEEKNO is only valid with YEARLY"),
        )
      }
      if by_year_day.length() > 0 && freq is (Daily | Weekly | Monthly) {
        return Err(
          rrule_error(
            "BAD_COMBINATION", "BYYEARDAY is not valid with DAILY, WEEKLY, or MONTHLY",
          ),
        )
      }
      if by_month_day.length() > 0 && freq is Weekly {
        return Err(
          rrule_error("BAD_COMBINATION", "BYMONTHDAY is not valid with WEEKLY"),
        )
      }
      if by_day.any(item => item.ordinal is Some(_)) &&
        (
          freq is (Secondly | Minutely | Hourly | Daily | Weekly) ||
          by_week_no.length() > 0
        ) {
        return Err(
          rrule_error(
            "BAD_COMBINATION", "numeric BYDAY is only valid with MONTHLY or YEARLY without BYWEEKNO",
          ),
        )
      }
      if by_set_pos.length() > 0 &&
        by_second.length() == 0 &&
        by_minute.length() == 0 &&
        by_hour.length() == 0 &&
        by_day.length() == 0 &&
        by_month_day.length() == 0 &&
        by_year_day.length() == 0 &&
        by_week_no.length() == 0 &&
        by_month.length() == 0 {
        return Err(
          rrule_error(
            "BAD_COMBINATION", "BYSETPOS requires another BY rule part",
          ),
        )
      }
      Ok({
        freq,
        interval,
        count,
        until,
        week_start,
        by_second,
        by_minute,
        by_hour,
        by_day,
        by_month_day,
        by_year_day,
        by_week_no,
        by_month,
        by_set_pos,
      })
    }
  }
}

///|
fn append_int_list(
  builder : StringBuilder,
  key : String,
  values : Array[Int],
) -> Unit {
  if values.length() == 0 {
    return
  }
  builder.write_string(";\{key}=")
  for index, value in values {
    if index > 0 {
      builder.write_char(',')
    }
    builder.write_object(value)
  }
}

///|
pub fn RecurrenceRule::to_ical(self : RecurrenceRule) -> String {
  let builder = StringBuilder()
  let freq = match self.freq {
    Secondly => "SECONDLY"
    Minutely => "MINUTELY"
    Hourly => "HOURLY"
    Daily => "DAILY"
    Weekly => "WEEKLY"
    Monthly => "MONTHLY"
    Yearly => "YEARLY"
  }
  builder.write_string("FREQ=\{freq}")
  if self.interval != 1 {
    builder.write_string(";INTERVAL=\{self.interval}")
  }
  match self.count {
    Some(value) => builder.write_string(";COUNT=\{value}")
    None => ()
  }
  match self.until {
    Some(value) => builder.write_string(";UNTIL=\{value.to_ical()}")
    None => ()
  }
  append_int_list(builder, "BYSECOND", self.by_second)
  append_int_list(builder, "BYMINUTE", self.by_minute)
  append_int_list(builder, "BYHOUR", self.by_hour)
  if self.by_day.length() > 0 {
    builder.write_string(";BYDAY=")
    for index, value in self.by_day {
      if index > 0 {
        builder.write_char(',')
      }
      match value.ordinal {
        Some(n) => builder.write_object(n)
        None => ()
      }
      builder.write_string(weekday_name(value.weekday))
    }
  }
  append_int_list(builder, "BYMONTHDAY", self.by_month_day)
  append_int_list(builder, "BYYEARDAY", self.by_year_day)
  append_int_list(builder, "BYWEEKNO", self.by_week_no)
  append_int_list(builder, "BYMONTH", self.by_month)
  append_int_list(builder, "BYSETPOS", self.by_set_pos)
  if self.week_start != 1 {
    builder.write_string(";WKST=\{weekday_name(self.week_start)}")
  }
  builder.to_string()
}

///|
fn int_contains(values : Array[Int], wanted : Int) -> Bool {
  for value in values {
    if value == wanted {
      return true
    }
  }
  false
}

///|
fn weeks_in_iso_year(year : Int) -> Int {
  let jan1 = Date::{ year, month: 1, day: 1 }.weekday()
  if jan1 == 4 || (jan1 == 3 && is_leap_year(year)) {
    53
  } else {
    52
  }
}

///|
fn iso_week(date : Date) -> (Int, Int) {
  let weekday = date.weekday()
  let thursday = date.add_days(4 - weekday)
  let iso_year = thursday.year
  let jan4 = Date::{ year: iso_year, month: 1, day: 4 }
  let week1_monday = jan4.add_days(1 - jan4.weekday())
  let week = (date.to_day_number() - week1_monday.to_day_number()).to_int() / 7 +
    1
  (iso_year, week)
}

///|
fn matches_signed_index(
  values : Array[Int],
  positive : Int,
  total : Int,
) -> Bool {
  if values.length() == 0 {
    return true
  }
  for value in values {
    if value == positive || (value < 0 && total + value + 1 == positive) {
      return true
    }
  }
  false
}

///|
fn matches_by_day(rule : RecurrenceRule, date : Date) -> Bool {
  if rule.by_day.length() == 0 {
    return true
  }
  for item in rule.by_day {
    if item.weekday != date.weekday() {
      continue
    }
    match item.ordinal {
      None => return true
      Some(ordinal) => {
        let use_month = rule.freq is Monthly || rule.by_month.length() > 0
        let position = if use_month {
          (date.day - 1) / 7 + 1
        } else {
          (date.day_of_year() - 1) / 7 + 1
        }
        let last_position = if use_month {
          let last = Date::{
            year: date.year,
            month: date.month,
            day: days_in_month(date.year, date.month),
          }
          (last.day - 1 - (last.weekday() - item.weekday + 7) % 7) / 7 + 1
        } else {
          let last = Date::{ year: date.year, month: 12, day: 31 }
          (last.day_of_year() - 1 - (last.weekday() - item.weekday + 7) % 7) / 7 +
          1
        }
        if ordinal == position ||
          (ordinal < 0 && ordinal == position - last_position - 1) {
          return true
        }
      }
    }
  }
  false
}

///|
fn date_matches(rule : RecurrenceRule, start : DateTime, date : Date) -> Bool {
  if rule.by_month.length() > 0 && !int_contains(rule.by_month, date.month) {
    return false
  }
  if !matches_signed_index(
      rule.by_month_day,
      date.day,
      days_in_month(date.year, date.month),
    ) {
    return false
  }
  let year_days = if is_leap_year(date.year) { 366 } else { 365 }
  if !matches_signed_index(rule.by_year_day, date.day_of_year(), year_days) {
    return false
  }
  if rule.by_week_no.length() > 0 {
    let (iso_year, week) = iso_week(date)
    if iso_year != date.year ||
      !matches_signed_index(rule.by_week_no, week, weeks_in_iso_year(iso_year)) {
      return false
    }
  }
  if !matches_by_day(rule, date) {
    return false
  }
  match rule.freq {
    Yearly if rule.by_month.length() == 0 &&
      rule.by_week_no.length() == 0 &&
      rule.by_year_day.length() == 0 &&
      rule.by_month_day.length() == 0 &&
      rule.by_day.length() == 0 =>
      date.month == start.date.month && date.day == start.date.day
    Monthly if rule.by_month_day.length() == 0 && rule.by_day.length() == 0 =>
      date.day == start.date.day
    Weekly if rule.by_day.length() == 0 =>
      date.weekday() == start.date.weekday()
    _ => true
  }
}

///|
fn period_start(
  rule : RecurrenceRule,
  start : DateTime,
  index : Int,
) -> DateTime {
  match rule.freq {
    Secondly => start.add_seconds((index * rule.interval).to_int64())
    Minutely => start.add_seconds((index * rule.interval).to_int64() * 60L)
    Hourly => start.add_seconds((index * rule.interval).to_int64() * 3600L)
    Daily =>
      DateTime::{
        date: start.date.add_days(index * rule.interval),
        time: start.time,
        zone: start.zone,
      }
    Weekly => {
      let delta = (start.date.weekday() - rule.week_start + 7) % 7
      {
        date: start.date.add_days(-delta + index * rule.interval * 7),
        time: start.time,
        zone: start.zone,
      }
    }
    Monthly => {
      let total = start.date.year * 12 +
        start.date.month -
        1 +
        index * rule.interval
      let year = total / 12
      let month = total % 12 + 1
      { date: { year, month, day: 1 }, time: start.time, zone: start.zone }
    }
    Yearly =>
      {
        date: {
          year: start.date.year + index * rule.interval,
          month: 1,
          day: 1,
        },
        time: start.time,
        zone: start.zone,
      }
  }
}

///|
fn period_day_count(freq : Frequency, period : DateTime) -> Int {
  match freq {
    Weekly => 7
    Monthly => days_in_month(period.date.year, period.date.month)
    Yearly => if is_leap_year(period.date.year) { 366 } else { 365 }
    _ => 1
  }
}

///|
fn values_or(values : Array[Int], fallback : Int) -> Array[Int] {
  if values.length() == 0 {
    [fallback]
  } else {
    values
  }
}

///|
fn period_candidates(
  rule : RecurrenceRule,
  start : DateTime,
  period : DateTime,
) -> Array[DateTime] {
  let result : Array[DateTime] = []
  let dates : Array[Date] = []
  match rule.freq {
    Secondly | Minutely | Hourly => dates.push(period.date)
    _ =>
      for offset in 0..<period_day_count(rule.freq, period) {
        dates.push(period.date.add_days(offset))
      }
  }
  for date in dates {
    if !date_matches(rule, start, date) {
      continue
    }
    let hours = match rule.freq {
      Secondly | Minutely | Hourly =>
        if rule.by_hour.length() == 0 {
          [period.time.hour]
        } else if int_contains(rule.by_hour, period.time.hour) {
          [period.time.hour]
        } else {
          []
        }
      _ => values_or(rule.by_hour, start.time.hour)
    }
    for hour in hours {
      let minutes = match rule.freq {
        Secondly | Minutely =>
          if rule.by_minute.length() == 0 {
            [period.time.minute]
          } else if int_contains(rule.by_minute, period.time.minute) {
            [period.time.minute]
          } else {
            []
          }
        Hourly => values_or(rule.by_minute, start.time.minute)
        _ => values_or(rule.by_minute, start.time.minute)
      }
      for minute in minutes {
        let seconds = match rule.freq {
          Secondly =>
            if rule.by_second.length() == 0 {
              [period.time.second]
            } else if int_contains(rule.by_second, period.time.second) {
              [period.time.second]
            } else {
              []
            }
          _ => values_or(rule.by_second, start.time.second)
        }
        for second in seconds {
          let candidate : DateTime = {
            date,
            time: { hour, minute, second },
            zone: start.zone,
          }
          if candidate.compare(start) >= 0 {
            result.push(candidate)
          }
        }
      }
    }
  }
  result.sort_by((a, b) => a.compare(b))
  if rule.by_set_pos.length() == 0 {
    return result
  }
  let selected : Array[DateTime] = []
  for position in rule.by_set_pos {
    let index = if position > 0 {
      position - 1
    } else {
      result.length() + position
    }
    if index >= 0 && index < result.length() {
      let candidate = result[index]
      if !selected.any(item => item == candidate) {
        selected.push(candidate)
      }
    }
  }
  selected.sort_by((a, b) => a.compare(b))
  selected
}

///|
pub(all) struct ExpansionLimits {
  max_occurrences : Int
  max_periods : Int
} derive(Eq, Debug)

///|
pub fn ExpansionLimits::default() -> ExpansionLimits {
  { max_occurrences: 10000, max_periods: 1000000 }
}

///|
/// Expand a recurrence rule inside a closed query interval. The explicit query
/// bounds and resource limits are mandatory safety properties, not optional
/// conveniences.
pub fn RecurrenceRule::between(
  self : RecurrenceRule,
  start : DateTime,
  from : DateTime,
  until : DateTime,
  limit? : Int = 1000,
  limits? : ExpansionLimits = ExpansionLimits::default(),
) -> Result[Array[DateTime], RRuleError] {
  if start.time.second == 60 {
    return Err(
      rrule_error(
        "LEAP_SECOND", "leap-second recurrence expansion is not supported",
      ),
    )
  }
  if until.compare(from) < 0 {
    return Err(rrule_error("BAD_WINDOW", "query end precedes query start"))
  }
  if limit <= 0 || limit > limits.max_occurrences {
    return Err(
      rrule_error(
        "BAD_LIMIT", "occurrence limit is outside the configured safety bound",
      ),
    )
  }
  let output : Array[DateTime] = []
  let mut emitted_total = 0
  let mut period_index = 0
  while period_index < limits.max_periods {
    let period = period_start(self, start, period_index)
    if period.compare(until) > 0 &&
      self.freq is (Secondly | Minutely | Hourly | Daily | Weekly) {
      break
    }
    if self.freq is (Monthly | Yearly) &&
      period.date.to_day_number() > until.date.to_day_number() {
      break
    }
    let candidates = period_candidates(self, start, period)
    for candidate in candidates {
      if self.until is Some(rule_until) && candidate.compare(rule_until) > 0 {
        return Ok(output)
      }
      emitted_total += 1
      if self.count is Some(max_count) && emitted_total > max_count {
        return Ok(output)
      }
      if candidate.compare(until) > 0 {
        return Ok(output)
      }
      if candidate.compare(from) >= 0 {
        output.push(candidate)
        if output.length() >= limit {
          return Ok(output)
        }
      }
    }
    period_index += 1
  }
  if period_index >= limits.max_periods {
    Err(
      rrule_error(
        "PERIOD_LIMIT", "recurrence expansion exceeded the configured period limit",
      ),
    )
  } else {
    Ok(output)
  }
}
