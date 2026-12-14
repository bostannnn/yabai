// Port of PublishedYear.kt. Keep behavior aligned with Android.
import Foundation

public func publishedYearOf(_ date: String?) -> Int? {
  guard let date,
    let year = kotlinIntOrNull(String(decoding: trimmed(date).utf16.prefix(4), as: UTF16.self)),
    isPlausiblePublishedYear(year)
  else { return nil }
  return year
}
public func isPlausiblePublishedYear(_ year: Int) -> Bool { (1000...9999).contains(year) }
