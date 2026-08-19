///|
/// A parameter attached to an iCalendar content line.
pub(all) struct Parameter {
  name : String
  values : Array[String]
} derive(Eq, Debug, ToJson, FromJson)

///|
/// A generic RFC 5545 property. Generic storage preserves extension properties
/// while typed helpers provide ergonomic access to standard properties.
pub(all) struct Property {
  name : String
  params : Array[Parameter]
  value : String
  line : Int
} derive(Eq, Debug, ToJson, FromJson)

///|
pub(all) struct Component {
  name : String
  properties : Array[Property]
  components : Array[Component]
} derive(Eq, Debug, ToJson, FromJson)

///|
pub(all) struct Calendar {
  root : Component
} derive(Eq, Debug, ToJson, FromJson)

///|
pub fn Property::new(
  name : String,
  value : String,
  params? : Array[Parameter] = [],
) -> Property {
  { name: ascii_upper(name), params, value, line: 0 }
}

///|
pub fn Component::new(name : String) -> Component {
  { name: ascii_upper(name), properties: [], components: [] }
}

///|
pub fn Calendar::new(prodid? : String = "-//MoonIcal//EN") -> Calendar {
  let root = Component::new("VCALENDAR")
  root.properties.push(Property::new("VERSION", "2.0"))
  root.properties.push(Property::new("PRODID", prodid))
  { root, }
}

///|
pub fn ascii_upper(text : String) -> String {
  let chars : Array[Char] = []
  for ch in text {
    if ch >= 'a' && ch <= 'z' {
      chars.push((ch.to_int() - 32).unsafe_to_char())
    } else {
      chars.push(ch)
    }
  }
  String::from_array(chars)
}

///|
pub fn ascii_lower(text : String) -> String {
  let chars : Array[Char] = []
  for ch in text {
    if ch >= 'A' && ch <= 'Z' {
      chars.push((ch.to_int() + 32).unsafe_to_char())
    } else {
      chars.push(ch)
    }
  }
  String::from_array(chars)
}

///|
pub fn Component::add_property(self : Component, property : Property) -> Unit {
  self.properties.push(property)
}

///|
pub fn Component::add_component(
  self : Component,
  component : Component,
) -> Unit {
  self.components.push(component)
}

///|
pub fn Component::first(self : Component, name : String) -> Property? {
  let wanted = ascii_upper(name)
  for property in self.properties {
    if property.name == wanted {
      return Some(property)
    }
  }
  None
}

///|
pub fn Component::all(self : Component, name : String) -> Array[Property] {
  let wanted = ascii_upper(name)
  self.properties.filter(p => p.name == wanted)
}

///|
pub fn Component::children(self : Component, name : String) -> Array[Component] {
  let wanted = ascii_upper(name)
  self.components.filter(c => c.name == wanted)
}

///|
pub fn Property::parameter(self : Property, name : String) -> Array[String]? {
  let wanted = ascii_upper(name)
  for parameter in self.params {
    if parameter.name == wanted {
      return Some(parameter.values)
    }
  }
  None
}

///|
pub fn Property::with_parameter(
  self : Property,
  name : String,
  values : Array[String],
) -> Property {
  let copy = Property::{
    name: self.name,
    params: self.params.copy(),
    value: self.value,
    line: self.line,
  }
  copy.params.push({ name: ascii_upper(name), values })
  copy
}

///|
/// Serialize the loss-preserving component tree as structured JSON. This format
/// is MoonIcal's model representation, not the separate JSCalendar standard.
pub fn Calendar::to_json_string(self : Calendar, indent? : Int = 2) -> String {
  @json.to_json(self).stringify(indent~)
}

///|
pub fn calendar_from_json(text : String) -> Result[Calendar, String] {
  try {
    let json = @json.parse(text)
    Ok(@json.from_json(json))
  } catch {
    error => Err(error.to_string())
  }
}
