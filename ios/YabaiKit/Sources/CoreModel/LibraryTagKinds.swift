// Port of LibraryTagKinds.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryTagKind: String, CaseIterable, Sendable, Hashable {
  case PLACE, ERA, THEME
}

public enum LibraryPlaceRegion: String, CaseIterable, Sendable, Hashable {
  case AMERICAS, EUROPE, RUSSIA_AND_AROUND, ASIA, MIDDLE_EAST_AND_AFRICA, OCEANIA, MADE_UP,
    ELSEWHERE
  public var label: String {
    switch self {
    case .AMERICAS: "Americas"
    case .EUROPE: "Europe"
    case .RUSSIA_AND_AROUND: "Russia and around"
    case .ASIA: "Asia"
    case .MIDDLE_EAST_AND_AFRICA: "Middle East and Africa"
    case .OCEANIA: "Oceania"
    case .MADE_UP: "Made-up places"
    case .ELSEWHERE: "Elsewhere"
    }
  }
}

public struct LibraryEraSlot: Hashable, Sendable, ModelCopying {
  public var label: String
  public var order: Int

  public init(
    label: String,
    order: Int
  ) {
    self.label = label
    self.order = order
  }
}

private let placeRegionByName: ModelStringMap<LibraryPlaceRegion> = [
  "americas": .AMERICAS,
  "north america": .AMERICAS,
  "south america": .AMERICAS,
  "central america": .AMERICAS,
  "latin america": .AMERICAS,
  "caribbean": .AMERICAS,
  "united states": .AMERICAS,
  "usa": .AMERICAS,
  "america": .AMERICAS,
  "new york": .AMERICAS,
  "new york city": .AMERICAS,
  "brooklyn": .AMERICAS,
  "manhattan": .AMERICAS,
  "los angeles": .AMERICAS,
  "hollywood": .AMERICAS,
  "san francisco": .AMERICAS,
  "silicon valley": .AMERICAS,
  "california": .AMERICAS,
  "chicago": .AMERICAS,
  "boston": .AMERICAS,
  "new orleans": .AMERICAS,
  "washington": .AMERICAS,
  "washington d.c.": .AMERICAS,
  "miami": .AMERICAS,
  "florida": .AMERICAS,
  "texas": .AMERICAS,
  "las vegas": .AMERICAS,
  "seattle": .AMERICAS,
  "detroit": .AMERICAS,
  "philadelphia": .AMERICAS,
  "new england": .AMERICAS,
  "alaska": .AMERICAS,
  "hawaii": .AMERICAS,
  "american south": .AMERICAS,
  "american west": .AMERICAS,
  "appalachia": .AMERICAS,
  "canada": .AMERICAS,
  "toronto": .AMERICAS,
  "montreal": .AMERICAS,
  "vancouver": .AMERICAS,
  "quebec": .AMERICAS,
  "mexico": .AMERICAS,
  "mexico city": .AMERICAS,
  "cuba": .AMERICAS,
  "havana": .AMERICAS,
  "jamaica": .AMERICAS,
  "haiti": .AMERICAS,
  "bahamas": .AMERICAS,
  "puerto rico": .AMERICAS,
  "dominican republic": .AMERICAS,
  "guatemala": .AMERICAS,
  "honduras": .AMERICAS,
  "nicaragua": .AMERICAS,
  "panama": .AMERICAS,
  "costa rica": .AMERICAS,
  "el salvador": .AMERICAS,
  "colombia": .AMERICAS,
  "venezuela": .AMERICAS,
  "peru": .AMERICAS,
  "lima": .AMERICAS,
  "chile": .AMERICAS,
  "argentina": .AMERICAS,
  "buenos aires": .AMERICAS,
  "brazil": .AMERICAS,
  "rio de janeiro": .AMERICAS,
  "são paulo": .AMERICAS,
  "sao paulo": .AMERICAS,
  "bolivia": .AMERICAS,
  "ecuador": .AMERICAS,
  "uruguay": .AMERICAS,
  "paraguay": .AMERICAS,
  "amazon": .AMERICAS,
  "patagonia": .AMERICAS,
  "europe": .EUROPE,
  "western europe": .EUROPE,
  "eastern europe": .EUROPE,
  "central europe": .EUROPE,
  "scandinavia": .EUROPE,
  "nordic countries": .EUROPE,
  "balkans": .EUROPE,
  "mediterranean": .EUROPE,
  "england": .EUROPE,
  "united kingdom": .EUROPE,
  "britain": .EUROPE,
  "great britain": .EUROPE,
  "uk": .EUROPE,
  "london": .EUROPE,
  "oxford": .EUROPE,
  "cambridge": .EUROPE,
  "manchester": .EUROPE,
  "liverpool": .EUROPE,
  "yorkshire": .EUROPE,
  "cornwall": .EUROPE,
  "scotland": .EUROPE,
  "edinburgh": .EUROPE,
  "glasgow": .EUROPE,
  "highlands": .EUROPE,
  "wales": .EUROPE,
  "ireland": .EUROPE,
  "northern ireland": .EUROPE,
  "dublin": .EUROPE,
  "belfast": .EUROPE,
  "france": .EUROPE,
  "paris": .EUROPE,
  "provence": .EUROPE,
  "normandy": .EUROPE,
  "marseille": .EUROPE,
  "germany": .EUROPE,
  "berlin": .EUROPE,
  "munich": .EUROPE,
  "hamburg": .EUROPE,
  "bavaria": .EUROPE,
  "austria": .EUROPE,
  "vienna": .EUROPE,
  "switzerland": .EUROPE,
  "geneva": .EUROPE,
  "zurich": .EUROPE,
  "italy": .EUROPE,
  "rome": .EUROPE,
  "venice": .EUROPE,
  "florence": .EUROPE,
  "milan": .EUROPE,
  "naples": .EUROPE,
  "sicily": .EUROPE,
  "tuscany": .EUROPE,
  "spain": .EUROPE,
  "madrid": .EUROPE,
  "barcelona": .EUROPE,
  "seville": .EUROPE,
  "andalusia": .EUROPE,
  "portugal": .EUROPE,
  "lisbon": .EUROPE,
  "porto": .EUROPE,
  "netherlands": .EUROPE,
  "amsterdam": .EUROPE,
  "belgium": .EUROPE,
  "brussels": .EUROPE,
  "luxembourg": .EUROPE,
  "liechtenstein": .EUROPE,
  "monaco": .EUROPE,
  "denmark": .EUROPE,
  "copenhagen": .EUROPE,
  "norway": .EUROPE,
  "oslo": .EUROPE,
  "sweden": .EUROPE,
  "stockholm": .EUROPE,
  "finland": .EUROPE,
  "helsinki": .EUROPE,
  "iceland": .EUROPE,
  "greenland": .EUROPE,
  "poland": .EUROPE,
  "warsaw": .EUROPE,
  "krakow": .EUROPE,
  "kraków": .EUROPE,
  "czech republic": .EUROPE,
  "czechia": .EUROPE,
  "prague": .EUROPE,
  "slovakia": .EUROPE,
  "hungary": .EUROPE,
  "budapest": .EUROPE,
  "romania": .EUROPE,
  "bucharest": .EUROPE,
  "transylvania": .EUROPE,
  "bulgaria": .EUROPE,
  "sofia": .EUROPE,
  "serbia": .EUROPE,
  "belgrade": .EUROPE,
  "croatia": .EUROPE,
  "bosnia": .EUROPE,
  "sarajevo": .EUROPE,
  "slovenia": .EUROPE,
  "montenegro": .EUROPE,
  "albania": .EUROPE,
  "north macedonia": .EUROPE,
  "macedonia": .EUROPE,
  "greece": .EUROPE,
  "athens": .EUROPE,
  "crete": .EUROPE,
  "cyprus": .EUROPE,
  "malta": .EUROPE,
  "vatican city": .EUROPE,
  "vatican": .EUROPE,
  "estonia": .EUROPE,
  "latvia": .EUROPE,
  "riga": .EUROPE,
  "lithuania": .EUROPE,
  "vilnius": .EUROPE,
  "yugoslavia": .EUROPE,
  "prussia": .EUROPE,
  "russia": .RUSSIA_AND_AROUND,
  "soviet union": .RUSSIA_AND_AROUND,
  "ussr": .RUSSIA_AND_AROUND,
  "moscow": .RUSSIA_AND_AROUND,
  "saint petersburg": .RUSSIA_AND_AROUND,
  "st. petersburg": .RUSSIA_AND_AROUND,
  "petersburg": .RUSSIA_AND_AROUND,
  "leningrad": .RUSSIA_AND_AROUND,
  "petrograd": .RUSSIA_AND_AROUND,
  "siberia": .RUSSIA_AND_AROUND,
  "urals": .RUSSIA_AND_AROUND,
  "volga": .RUSSIA_AND_AROUND,
  "crimea": .RUSSIA_AND_AROUND,
  "ukraine": .RUSSIA_AND_AROUND,
  "kyiv": .RUSSIA_AND_AROUND,
  "kiev": .RUSSIA_AND_AROUND,
  "odesa": .RUSSIA_AND_AROUND,
  "odessa": .RUSSIA_AND_AROUND,
  "kharkiv": .RUSSIA_AND_AROUND,
  "lviv": .RUSSIA_AND_AROUND,
  "belarus": .RUSSIA_AND_AROUND,
  "minsk": .RUSSIA_AND_AROUND,
  "moldova": .RUSSIA_AND_AROUND,
  "caucasus": .RUSSIA_AND_AROUND,
  "georgia": .RUSSIA_AND_AROUND,
  "tbilisi": .RUSSIA_AND_AROUND,
  "armenia": .RUSSIA_AND_AROUND,
  "yerevan": .RUSSIA_AND_AROUND,
  "azerbaijan": .RUSSIA_AND_AROUND,
  "baku": .RUSSIA_AND_AROUND,
  "chechnya": .RUSSIA_AND_AROUND,
  "central asia": .RUSSIA_AND_AROUND,
  "kazakhstan": .RUSSIA_AND_AROUND,
  "uzbekistan": .RUSSIA_AND_AROUND,
  "samarkand": .RUSSIA_AND_AROUND,
  "turkmenistan": .RUSSIA_AND_AROUND,
  "kyrgyzstan": .RUSSIA_AND_AROUND,
  "tajikistan": .RUSSIA_AND_AROUND,
  "asia": .ASIA,
  "east asia": .ASIA,
  "southeast asia": .ASIA,
  "south asia": .ASIA,
  "japan": .ASIA,
  "tokyo": .ASIA,
  "kyoto": .ASIA,
  "osaka": .ASIA,
  "hiroshima": .ASIA,
  "nagasaki": .ASIA,
  "hokkaido": .ASIA,
  "okinawa": .ASIA,
  "china": .ASIA,
  "beijing": .ASIA,
  "peking": .ASIA,
  "shanghai": .ASIA,
  "hong kong": .ASIA,
  "macau": .ASIA,
  "taiwan": .ASIA,
  "taipei": .ASIA,
  "tibet": .ASIA,
  "manchuria": .ASIA,
  "korea": .ASIA,
  "south korea": .ASIA,
  "seoul": .ASIA,
  "north korea": .ASIA,
  "pyongyang": .ASIA,
  "mongolia": .ASIA,
  "india": .ASIA,
  "delhi": .ASIA,
  "new delhi": .ASIA,
  "mumbai": .ASIA,
  "bombay": .ASIA,
  "kolkata": .ASIA,
  "calcutta": .ASIA,
  "kashmir": .ASIA,
  "pakistan": .ASIA,
  "karachi": .ASIA,
  "lahore": .ASIA,
  "bangladesh": .ASIA,
  "sri lanka": .ASIA,
  "nepal": .ASIA,
  "kathmandu": .ASIA,
  "himalayas": .ASIA,
  "bhutan": .ASIA,
  "afghanistan": .ASIA,
  "kabul": .ASIA,
  "myanmar": .ASIA,
  "burma": .ASIA,
  "thailand": .ASIA,
  "bangkok": .ASIA,
  "vietnam": .ASIA,
  "hanoi": .ASIA,
  "saigon": .ASIA,
  "ho chi minh city": .ASIA,
  "cambodia": .ASIA,
  "laos": .ASIA,
  "malaysia": .ASIA,
  "kuala lumpur": .ASIA,
  "singapore": .ASIA,
  "indonesia": .ASIA,
  "jakarta": .ASIA,
  "bali": .ASIA,
  "java": .ASIA,
  "philippines": .ASIA,
  "manila": .ASIA,
  "middle east": .MIDDLE_EAST_AND_AFRICA,
  "near east": .MIDDLE_EAST_AND_AFRICA,
  "arabia": .MIDDLE_EAST_AND_AFRICA,
  "israel": .MIDDLE_EAST_AND_AFRICA,
  "jerusalem": .MIDDLE_EAST_AND_AFRICA,
  "tel aviv": .MIDDLE_EAST_AND_AFRICA,
  "palestine": .MIDDLE_EAST_AND_AFRICA,
  "gaza": .MIDDLE_EAST_AND_AFRICA,
  "lebanon": .MIDDLE_EAST_AND_AFRICA,
  "beirut": .MIDDLE_EAST_AND_AFRICA,
  "syria": .MIDDLE_EAST_AND_AFRICA,
  "damascus": .MIDDLE_EAST_AND_AFRICA,
  "jordan": .MIDDLE_EAST_AND_AFRICA,
  "iraq": .MIDDLE_EAST_AND_AFRICA,
  "baghdad": .MIDDLE_EAST_AND_AFRICA,
  "iran": .MIDDLE_EAST_AND_AFRICA,
  "persia": .MIDDLE_EAST_AND_AFRICA,
  "tehran": .MIDDLE_EAST_AND_AFRICA,
  "turkey": .MIDDLE_EAST_AND_AFRICA,
  "istanbul": .MIDDLE_EAST_AND_AFRICA,
  "constantinople": .MIDDLE_EAST_AND_AFRICA,
  "ottoman empire": .MIDDLE_EAST_AND_AFRICA,
  "anatolia": .MIDDLE_EAST_AND_AFRICA,
  "saudi arabia": .MIDDLE_EAST_AND_AFRICA,
  "mecca": .MIDDLE_EAST_AND_AFRICA,
  "yemen": .MIDDLE_EAST_AND_AFRICA,
  "oman": .MIDDLE_EAST_AND_AFRICA,
  "kuwait": .MIDDLE_EAST_AND_AFRICA,
  "qatar": .MIDDLE_EAST_AND_AFRICA,
  "dubai": .MIDDLE_EAST_AND_AFRICA,
  "united arab emirates": .MIDDLE_EAST_AND_AFRICA,
  "africa": .MIDDLE_EAST_AND_AFRICA,
  "north africa": .MIDDLE_EAST_AND_AFRICA,
  "west africa": .MIDDLE_EAST_AND_AFRICA,
  "east africa": .MIDDLE_EAST_AND_AFRICA,
  "southern africa": .MIDDLE_EAST_AND_AFRICA,
  "sahara": .MIDDLE_EAST_AND_AFRICA,
  "egypt": .MIDDLE_EAST_AND_AFRICA,
  "cairo": .MIDDLE_EAST_AND_AFRICA,
  "alexandria": .MIDDLE_EAST_AND_AFRICA,
  "libya": .MIDDLE_EAST_AND_AFRICA,
  "tunisia": .MIDDLE_EAST_AND_AFRICA,
  "algeria": .MIDDLE_EAST_AND_AFRICA,
  "algiers": .MIDDLE_EAST_AND_AFRICA,
  "morocco": .MIDDLE_EAST_AND_AFRICA,
  "casablanca": .MIDDLE_EAST_AND_AFRICA,
  "tangier": .MIDDLE_EAST_AND_AFRICA,
  "sudan": .MIDDLE_EAST_AND_AFRICA,
  "ethiopia": .MIDDLE_EAST_AND_AFRICA,
  "eritrea": .MIDDLE_EAST_AND_AFRICA,
  "somalia": .MIDDLE_EAST_AND_AFRICA,
  "kenya": .MIDDLE_EAST_AND_AFRICA,
  "nairobi": .MIDDLE_EAST_AND_AFRICA,
  "tanzania": .MIDDLE_EAST_AND_AFRICA,
  "zanzibar": .MIDDLE_EAST_AND_AFRICA,
  "uganda": .MIDDLE_EAST_AND_AFRICA,
  "rwanda": .MIDDLE_EAST_AND_AFRICA,
  "burundi": .MIDDLE_EAST_AND_AFRICA,
  "congo": .MIDDLE_EAST_AND_AFRICA,
  "dr congo": .MIDDLE_EAST_AND_AFRICA,
  "nigeria": .MIDDLE_EAST_AND_AFRICA,
  "lagos": .MIDDLE_EAST_AND_AFRICA,
  "ghana": .MIDDLE_EAST_AND_AFRICA,
  "senegal": .MIDDLE_EAST_AND_AFRICA,
  "mali": .MIDDLE_EAST_AND_AFRICA,
  "ivory coast": .MIDDLE_EAST_AND_AFRICA,
  "sierra leone": .MIDDLE_EAST_AND_AFRICA,
  "liberia": .MIDDLE_EAST_AND_AFRICA,
  "cameroon": .MIDDLE_EAST_AND_AFRICA,
  "angola": .MIDDLE_EAST_AND_AFRICA,
  "mozambique": .MIDDLE_EAST_AND_AFRICA,
  "zimbabwe": .MIDDLE_EAST_AND_AFRICA,
  "zambia": .MIDDLE_EAST_AND_AFRICA,
  "botswana": .MIDDLE_EAST_AND_AFRICA,
  "namibia": .MIDDLE_EAST_AND_AFRICA,
  "south africa": .MIDDLE_EAST_AND_AFRICA,
  "johannesburg": .MIDDLE_EAST_AND_AFRICA,
  "cape town": .MIDDLE_EAST_AND_AFRICA,
  "madagascar": .MIDDLE_EAST_AND_AFRICA,
  "oceania": .OCEANIA,
  "australia": .OCEANIA,
  "sydney": .OCEANIA,
  "melbourne": .OCEANIA,
  "outback": .OCEANIA,
  "new zealand": .OCEANIA,
  "pacific islands": .OCEANIA,
  "polynesia": .OCEANIA,
  "tahiti": .OCEANIA,
  "papua new guinea": .OCEANIA,
  "fiji": .OCEANIA,
  "arctic": .ELSEWHERE,
  "antarctica": .ELSEWHERE,
  "antarctic": .ELSEWHERE,
  "north pole": .ELSEWHERE,
  "south pole": .ELSEWHERE,
  "atlantic ocean": .ELSEWHERE,
  "pacific ocean": .ELSEWHERE,
  "indian ocean": .ELSEWHERE,
  "at sea": .ELSEWHERE,
]

public func libraryTagGuess(_ tag: String) -> LibraryTagChoice? {
  let key = libraryTagKey(tag)
  if let region = placeRegionByName[key] { return LibraryTagChoice(kind: .PLACE, region: region) }
  return namedSlots[key] != nil || namedPeriods.contains(key)
    || regexGroups(decadePattern, key) != nil || regexGroups(centuryPattern, key) != nil
    ? LibraryTagChoice(kind: .ERA) : nil
}
public func libraryPlaceRegionGuess(_ name: String) -> LibraryPlaceRegion? {
  placeRegionByName[libraryTagKey(name)]
}
private let decadePattern = #"^([0-9]{3}0)s$"#
private let centuryPattern = #"^([0-9]{1,2})(?:st|nd|rd|th) century( bc| bce)?$"#
private let futureSlot = LibraryEraSlot(label: "Future", order: 9000)
private func centurySlot(_ century: Int) -> LibraryEraSlot? {
  switch century {
  case ...5: LibraryEraSlot(label: "Ancient", order: 100)
  case ...14: LibraryEraSlot(label: "Middle Ages", order: 200)
  case 15...19: LibraryEraSlot(label: "\((century - 1) * 100)s", order: 1000 + century)
  case 21: LibraryEraSlot(label: "21st c.", order: 5000)
  case 22...: futureSlot
  default: nil
  }
}
public func libraryEraSlot(_ tag: String) -> LibraryEraSlot? {
  let key = libraryTagKey(tag)
  if let slot = namedSlots[key] { return slot }
  if let groups = regexGroups(decadePattern, key), let year = Int(groups[1]) {
    return year >= 1900
      ? LibraryEraSlot(label: "\(year)s", order: 2000 + year) : centurySlot(year / 100 + 1)
  }
  if let groups = regexGroups(centuryPattern, key), let century = Int(groups[1]) {
    if !groups[2].isEmpty { return LibraryEraSlot(label: "Ancient", order: 100) }
    return century == 20 ? nil : centurySlot(century)
  }
  return nil
}
public func libraryEraPile(_ label: String) -> LibraryEraSlot? {
  if let slot = libraryEraSlot(label), caseInsensitiveCompare(slot.label, label) == 0 {
    return slot
  }
  return (Array(namedSlots.values) + [LibraryEraSlot(label: "21st c.", order: 5000)]).first {
    libraryTagKey($0.label) == libraryTagKey(label)
  }
}
private let namedSlots: ModelStringMap<LibraryEraSlot> = {
  var result: ModelStringMap<LibraryEraSlot> = [:]
  for (names, label, order) in [
    (["prehistory", "stone age", "bronze age", "iron age"], "Prehistory", 0),
    (["ancient world", "antiquity", "classical antiquity"], "Ancient", 100),
    (["middle ages", "medieval", "viking age"], "Middle Ages", 200),
    (["renaissance"], "Renaissance", 300),
    (["future", "near future", "far future"], "Future", 9000),
  ] { for name in names { result[name] = LibraryEraSlot(label: label, order: order) } }
  return result
}()
private let namedPeriods: ModelStringSet = [
  "world war i", "world war ii", "first world war", "second world war", "cold war",
  "interwar period",
  "victorian era", "edwardian era", "regency era", "georgian era", "tudor era", "elizabethan era",
  "soviet era", "russian revolution", "russian civil war", "perestroika", "napoleonic wars",
  "french revolution", "industrial revolution", "enlightenment", "great depression", "gilded age",
  "belle époque", "belle epoque", "roaring twenties", "jazz age", "space age", "crusades",
  "hundred years' war", "thirty years' war", "american civil war", "american revolution",
  "vietnam war", "korean war", "spanish civil war", "edo period", "meiji era", "heian period",
  "reconstruction era", "wild west", "holocaust",
]

extension LibraryEraSlot {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && lhs.order == rhs.order
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(self.order)
  }
}
