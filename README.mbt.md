# MoonIcal

[English](#english) · [中文](#中文)

MoonIcal is a pure MoonBit RFC 5545 toolkit: it parses, writes, validates, and
expands iCalendar (`.ics`) data. The same core library runs on native, JS, Wasm,
and Wasm-GC; a native CLI makes it useful in shell scripts and CI.

## English

### Why it exists

Calendar interchange looks simple until recurring events, exclusions, folded
lines, time representations, and hostile unbounded rules meet. MoonIcal gives
MoonBit applications one reusable implementation instead of forcing each
service or Wasm app to invent its own parser.

MoonBit already has calendar and recurrence packages. MoonIcal's specific
scope is strict, deterministic and resource-bounded interchange across native,
JS, Wasm and Wasm-GC. See the [ecosystem comparison](docs/ecosystem-comparison.md)
for an explicit overlap and differentiation analysis.

### Features

- Loss-preserving VCALENDAR/component/property model.
- CRLF/LF/CR input, RFC line unfolding, parameters, quoting, and TEXT escapes.
- Gregorian DATE and DATE-TIME arithmetic for years 1 through 9999.
- DURATION parsing and formatting.
- RRULE parser and bounded recurrence expansion:
  - SECONDLY, MINUTELY, HOURLY, DAILY, WEEKLY, MONTHLY, YEARLY;
  - INTERVAL, COUNT, UNTIL, WKST;
  - every standard BYSECOND/BYMINUTE/BYHOUR/BYDAY/BYMONTHDAY/BYYEARDAY/
    BYWEEKNO/BYMONTH/BYSETPOS selector.
- VEVENT occurrence sets with RDATE and EXDATE.
- Semantic diagnostics and merged free/busy intervals.
- Deterministic formatting and a native CLI.
- Configurable parser and expansion limits for untrusted input.

See [the compatibility matrix](docs/compatibility.md) and
[documented limits](docs/limitations.md) before adopting the semantic APIs.

### Install

After the first mooncakes.io release:

```bash
moon add WQ-131/moonical@0.1.0
```

Import the package from `moon.pkg`:

```moonbit nocheck
///|
import {
  "WQ-131/moonical" @ical,
}
```

### Parse and validate

```moonbit check
///|
test {
  let source =
    #|BEGIN:VCALENDAR
    #|VERSION:2.0
    #|PRODID:-//Example//EN
    #|BEGIN:VEVENT
    #|UID:planning@example.com
    #|DTSTART:20260824T090000Z
    #|DURATION:PT1H
    #|SUMMARY:Planning
    #|END:VEVENT
    #|END:VCALENDAR

  guard @moonical.parse_calendar(source) is Ok(calendar) else {
    fail("calendar did not parse")
  }
  assert_false(@moonical.diagnostics_have_errors(calendar.validate()))
  assert_eq(calendar.root.children("VEVENT").length(), 1)
}
```

### Expand a recurrence

```moonbit check
///|
test {
  let rule = @moonical.parse_rrule(
    "FREQ=MONTHLY;COUNT=3;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1",
  ).unwrap()
  let start = @moonical.DateTime::parse("20260101T090000Z").unwrap()
  let from = @moonical.DateTime::parse("20260101T000000Z").unwrap()
  let until = @moonical.DateTime::parse("20260401T000000Z").unwrap()
  let dates = rule.between(start, from, until).unwrap()
  assert_eq(dates.map(date => date.to_ical()), [
    "20260130T090000Z", "20260227T090000Z", "20260331T090000Z",
  ])
}
```

### Build an event

```moonbit check
///|
test {
  let calendar = @moonical.Calendar::new(prodid="-//Example Corp//EN")
  let start = @moonical.DateTime::parse("20260824T090000Z").unwrap()
  calendar.root.add_component(
    @moonical.Component::event(
      "planning@example.com",
      start,
      summary="Weekly planning",
      duration_seconds=3600L,
    ),
  )
  assert_true(calendar.to_ical().contains("SUMMARY:Weekly planning"))
}
```

### CLI

Run from this repository:

```bash
moon run cmd/main -- validate examples/fixtures/team-calendar.ics
moon run cmd/main -- validate examples/fixtures/team-calendar.ics --strict --json
moon run cmd/main -- format examples/fixtures/team-calendar.ics
moon run cmd/main -- list examples/fixtures/team-calendar.ics
moon run cmd/main -- to-json examples/fixtures/team-calendar.ics
moon run cmd/main -- expand examples/fixtures/team-calendar.ics \
  --from 20260820T000000Z --to 20260915T000000Z
moon run cmd/main -- freebusy examples/fixtures/team-calendar.ics \
  --from 20260820T000000Z --to 20260915T000000Z
```

`format --write` overwrites the named file with canonical output. Use source
control when formatting valuable calendars.

`to-json` and `from-json` convert the complete generic component tree. This
loss-preserving representation is MoonIcal JSON, not the JSCalendar standard.

`validate --strict` treats warnings as a failing exit status for CI.
`validate --json` emits a stable report with error and warning counts.

### Development and verification

```bash
moon update
moon info
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all --deny-warn
moon run examples/meeting
moon package --list
```

The GitHub Actions workflow checks, builds, and tests the library against all
four targets, verifies generated interfaces and packaging, and runs native CLI
smoke tests. Tests cover parsing, roundtrips, malformed input,
Gregorian boundaries, recurrence selectors, recurrence-set exclusions,
validation, and free/busy merging.

### Project boundaries

MoonIcal is not a CalDAV server, an email invitation client, a bundled timezone
database, or a calendar UI. The generic parser preserves VTODO, VJOURNAL,
VALARM, VFREEBUSY, VTIMEZONE, and extension data, while v0.1 high-level semantic
operations focus on VEVENT.

The most important safety rule is simple: recurrence expansion always takes a
closed query interval and a result limit. Parser line count, line length,
component depth, and property count are bounded too.

### Documentation

- [Architecture](docs/architecture.md)
- [Compatibility](docs/compatibility.md)
- [Limitations](docs/limitations.md)
- [Ecosystem comparison and positioning](docs/ecosystem-comparison.md)
- [OSC2026 acceptance self-check](docs/acceptance-self-check.md)
- [Source and license provenance](SOURCES.md)
- [Security policy](SECURITY.md)
- [Contributing](CONTRIBUTING.md)
- [Changelog](CHANGELOG.md)

### License

Apache-2.0. The implementation is original MoonBit code based on RFC 5545 and
does not copy another language library. See [SOURCES.md](SOURCES.md).

## 中文

### 项目用途

MoonIcal 是 MoonBit 原生的 iCalendar（`.ics`）基础库和命令行工具，面向：

- 日历、会议和预约服务；
- 课程表、提醒和排班系统；
- 需要导入或导出 `.ics` 的 Wasm/前端应用；
- 需要在 CI 中检查日历文件的项目。

项目不是简单的文本切割器。它处理内容行折叠、参数和转义，并实现有边界
的 RRULE 重复事件计算、RDATE/EXDATE 集合运算、语义检查和忙闲区间合并。

MoonBit 生态中已经存在日历和重复规则项目。MoonIcal 的差异化定位是严格、
确定性、有资源边界并可跨 Native、JS、Wasm、Wasm-GC 使用的交换基础设施；
与现有项目的逐项比较见
[生态对比与项目定位](docs/ecosystem-comparison.md)。

### 快速验证

```bash
moon update
moon info
moon fmt --check
moon check --target all --deny-warn
moon build --target all
moon test --target all --deny-warn
moon run examples/meeting
moon run cmd/main -- validate examples/fixtures/team-calendar.ics
moon run cmd/main -- expand examples/fixtures/team-calendar.ics \
  --from 20260820T000000Z --to 20260915T000000Z
```

### 已支持范围

- VCALENDAR/VEVENT 主要语义；
- 通用组件树，可无损保留未知组件和 `X-*` 扩展；
- DATE、DATE-TIME、DURATION；
- 七种 RRULE 频率和标准 BY* 选择器；
- COUNT、UNTIL、INTERVAL、WKST、BYSETPOS；
- RDATE、EXDATE；
- 日历校验、事件展开和 Free/Busy；
- Native CLI，核心库支持 Native、JS、Wasm、Wasm-GC。

### 明确不支持的范围

- CalDAV 网络服务和厂商日历 API；
- 内置 IANA 时区数据库；
- 图形界面；
- iTIP/iMIP 邮件邀请；
- RECURRENCE-ID 覆盖事件的自动合并；
- VTODO、VJOURNAL 等组件的高级语义计算。

完整边界见 [docs/limitations.md](docs/limitations.md)。所有输入限制和重复展开
上限均属于公开 API 设计，避免不可信 `.ics` 文件造成无限计算或内存占用。

仓库验收证据和仍需在外部平台完成的事项见
[OSC2026 验收自查](docs/acceptance-self-check.md)。

### 发布

发布前确认 `moon.mod` 中模块名前缀与实际 mooncakes.io 用户名一致，然后：

```bash
moon login
moon package --list
moon publish
```

项目使用 Apache-2.0 许可证，规范和来源记录见 [SOURCES.md](SOURCES.md)。
