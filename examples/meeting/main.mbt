///|
fn main {
  let calendar = @ical.Calendar::new(prodid="-//MoonIcal Example//EN")
  let start = @ical.DateTime::parse("20260824T090000Z").unwrap()
  let event = @ical.Component::event(
    "planning@example.com",
    start,
    summary="Weekly planning",
    duration_seconds=3600L,
  )
  event.add_property(
    @ical.Property::new("RRULE", "FREQ=WEEKLY;COUNT=4;BYDAY=MO"),
  )
  calendar.root.add_component(event)
  println(calendar.to_ical())
}
