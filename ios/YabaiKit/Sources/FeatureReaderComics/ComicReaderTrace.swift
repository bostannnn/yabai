import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import os

private let comicSignposter = OSSignposter(
  subsystem: "com.example.unifiedreader", category: "ComicReader")
// Signpost names are static on Apple; all Kotlin call sites use static section names.
public func traceComicReaderSection<T>(sectionName: StaticString, block: () throws -> T) rethrows
  -> T
{
  let interval = comicSignposter.beginInterval(sectionName)
  defer { comicSignposter.endInterval(sectionName, interval) }
  return try block()
}
