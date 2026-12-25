///|
/// Date parsing for feed timestamps: RFC 822 (RSS pubDate) and
/// ISO 8601 (Atom updated/published). Returns Unix epoch seconds,
/// 0 when unparseable. Pure functions, no timezone database:
/// numeric offsets and GMT/UTC are handled, named zones other
/// than GMT/UTC are treated as UTC.

///|
/// Days since 1970-01-01 for a civil date (Howard Hinnant algorithm).
pub fn days_from_civil(y0 : Int64, m : Int64, d : Int64) -> Int64 {
  let y : Int64 = if m <= 2 { y0 - 1 } else { y0 }
  let era : Int64 = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe : Int64 = y - era * 400
  let mp : Int64 = (m + 9) % 12
  let doy : Int64 = (153 * mp + 2) / 5 + d - 1
  let doe : Int64 = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Inverse of days_from_civil: (year, month, day).
pub fn civil_from_days(z0 : Int64) -> (Int64, Int64, Int64) {
  let z : Int64 = z0 + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe : Int64 = z - era * 146097
  let yoe : Int64 = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y : Int64 = yoe + era * 400
  let doy : Int64 = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp : Int64 = (5 * doy + 2) / 153
  let d : Int64 = doy - (153 * mp + 2) / 5 + 1
  let m : Int64 = if mp < 10 { mp + 3 } else { mp - 9 }
  ((if m <= 2 { y + 1 } else { y } : Int64), m, d)
}

///|
fn parse_uint(s : String) -> Int64 {
  let mut n : Int64 = 0
  let mut any = false
  for c in s {
    if c >= '0' && c <= '9' {
      n = n * 10 + (c.to_int() - '0'.to_int()).to_int64()
      any = true
    } else {
      return if any { n } else { -1 }
    }
  }
  if any { n } else { -1 }
}

///|
fn month_of(name : String) -> Int64 {
  match name.to_lower() {
    "jan" => 1
    "feb" => 2
    "mar" => 3
    "apr" => 4
    "may" => 5
    "jun" => 6
    "jul" => 7
    "aug" => 8
    "sep" => 9
    "oct" => 10
    "nov" => 11
    "dec" => 12
    _ => 0
  }
}

///|
/// Offset seconds for "+0800" / "-0530" / "GMT" / "UTC" / "Z".
fn tz_offset_seconds(tz : String) -> Int64 {
  let t = tz.trim().to_owned()
  if t.length() == 5 && (t.has_prefix("+") || t.has_prefix("-")) {
    let sign : Int64 = if t.has_prefix("-") { -1 } else { 1 }
    let hh = parse_uint(t[1:3].to_owned())
    let mm = parse_uint(t[3:5].to_owned())
    if hh < 0 || mm < 0 {
      0
    } else {
      sign * (hh * 3600 + mm * 60)
    }
  } else {
    0
  }
}

///|
fn hms_seconds(hms : String) -> Int64 {
  let parts : Array[String] = []
  for p in hms.split(":") {
    parts.push(p.to_owned())
  }
  if parts.length() < 2 {
    return -1
  }
  let h = parse_uint(parts[0])
  let m = parse_uint(parts[1])
  let s = if parts.length() > 2 { parse_uint(parts[2]) } else { 0 }
  if h < 0 || m < 0 || s < 0 {
    -1
  } else {
    h * 3600 + m * 60 + s
  }
}

///|
/// "Wed, 23 Dec 2026 19:17:45 +0000" / "23 Dec 2026 19:17 GMT".
pub fn parse_rfc822(s : String) -> Int64 {
  let tokens : Array[String] = []
  for p in s.replace_all(old=",", new=" ").split(" ") {
    let t = p.trim().to_owned()
    if t != "" {
      tokens.push(t)
    }
  }
  // find month token, day is before it, year after it
  let mut mi = -1
  for i in 0..<tokens.length() {
    if month_of(tokens[i]) > 0 {
      mi = i
      break
    }
  }
  if mi < 1 || mi + 1 >= tokens.length() {
    return 0
  }
  let day = parse_uint(tokens[mi - 1])
  let month = month_of(tokens[mi])
  let year = parse_uint(tokens[mi + 1])
  if day <= 0 || year <= 0 {
    return 0
  }
  let mut secs : Int64 = 0
  let mut offset : Int64 = 0
  if mi + 2 < tokens.length() {
    secs = hms_seconds(tokens[mi + 2])
    if secs < 0 {
      secs = 0
    }
  }
  if mi + 3 < tokens.length() {
    offset = tz_offset_seconds(tokens[mi + 3])
  }
  days_from_civil(year, month, day) * 86400 + secs - offset
}

///|
/// "2026-10-15T11:50:21Z" / "2026-10-15T19:50:21+08:00" / date only.
pub fn parse_iso8601(s : String) -> Int64 {
  let t = s.trim().to_owned()
  if t.length() < 10 {
    return 0
  }
  let year = parse_uint(t[0:4].to_owned())
  let month = parse_uint(t[5:7].to_owned())
  let day = parse_uint(t[8:10].to_owned())
  if year <= 0 || month < 1 || month > 12 || day < 1 || day > 31 {
    return 0
  }
  let mut secs : Int64 = 0
  let mut offset : Int64 = 0
  if t.length() > 19 && t[10:11].to_owned() == "T" {
    secs = hms_seconds(t[11:19].to_owned())
    if secs < 0 {
      secs = 0
    }
    if t.length() > 19 {
      let rest = t[19:].to_owned()
      // skip fractional seconds ".123"
      let zone = match rest.split_once("+") {
        Some((_, z)) => "+" + z.to_owned()
        None =>
          match rest.split_once("-") {
            Some((_, z)) => "-" + z.to_owned()
            None => rest
          }
      }
      let zc = zone.replace_all(old=":", new="")
      offset = tz_offset_seconds(zc)
    }
  }
  days_from_civil(year, month, day) * 86400 + secs - offset
}

///|
/// Dispatch by shape: ISO starts with 4 digits and '-', else RFC 822.
pub fn parse_feed_date(s : String) -> Int64 {
  let t = s.trim().to_owned()
  if t.length() >= 10 && t[4:5].to_owned() == "-" {
    parse_iso8601(t)
  } else if t == "" {
    0
  } else {
    parse_rfc822(t)
  }
}

///|
/// Age in whole days; -1 when published is unknown (0).
pub fn age_days(now_sec : Int64, published : Int64) -> Int32 {
  if published <= 0 {
    -1
  } else if now_sec <= published {
    0
  } else {
    ((now_sec - published) / 86400).to_int()
  }
}

///|
fn pad2(n : Int64) -> String {
  if n < 10 { "0\{n}" } else { "\{n}" }
}

///|
/// "YYYY-MM-DD" in UTC for an epoch second.
pub fn format_date(epoch_sec : Int64) -> String {
  let (y, m, d) = civil_from_days(epoch_sec / 86400)
  "\{y}-\{pad2(m)}-\{pad2(d)}"
}

///|
test "civil roundtrip" {
  let days = days_from_civil(2026, 12, 25)
  let (y, m, d) = civil_from_days(days)
  assert_eq(y, 2026)
  assert_eq(m, 12)
  assert_eq(d, 25)
  assert_eq(days_from_civil(1970, 1, 1), 0)
}

///|
test "parse rfc822 gmt and offset" {
  // 2026-12-23 19:17:45 UTC
  let a = parse_rfc822("Wed, 23 Dec 2026 19:17:45 +0000")
  assert_eq(format_date(a), "2026-12-23")
  // same instant written in +0800
  let b = parse_rfc822("Thu, 24 Dec 2026 03:17:45 +0800")
  assert_eq(a, b)
  assert_eq(parse_rfc822("garbage"), 0)
}

///|
test "parse iso8601 z and offset" {
  let a = parse_iso8601("2026-10-15T11:50:21Z")
  let b = parse_iso8601("2026-10-15T19:50:21+08:00")
  assert_eq(a, b)
  assert_eq(format_date(a), "2026-10-15")
  assert_eq(parse_iso8601("2026-10-15"), a - 11 * 3600 - 50 * 60 - 21)
  assert_eq(parse_iso8601("nope"), 0)
}

///|
test "age days and unknown" {
  let now = parse_iso8601("2026-12-25T12:00:00Z")
  assert_eq(age_days(now, parse_iso8601("2026-12-24T12:00:00Z")), 1)
  assert_eq(age_days(now, 0), -1)
  assert_eq(age_days(now, now + 3600), 0)
}
