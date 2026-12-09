import Foundation
import Testing

@testable import CoreModel

struct ComicVolumeNamesTest {

  @Test("Kavita's volume chapters read as volumes")
  func case1() throws {
    let volume = ComicMetadata(series: "Goodbye, Eri", issueTitle: "Chapter v1", issueNumber: "v1")
    #expect(volume.volumeNumber() == "1")
    #expect(volume.ownIssueTitle() == nil)
    #expect(comicVolumeLabel("1") == "Volume 1")
  }
  @Test("volume numbers in their usual spellings")
  func case2() throws {
    #expect(comicVolumeNumber("v1") == "1")
    #expect(comicVolumeNumber("Vol. 12") == "12")
    #expect(comicVolumeNumber("volume 2.5") == "2.5")
    for value: String? in ["12", "vision", nil] { #expect(comicVolumeNumber(value) == nil) }
  }
  @Test("real titles and plain issue numbers are kept")
  func case3() throws {
    let issue = ComicMetadata(
      series: "Swamp Thing", issueTitle: "Issue #52 - Natural Consequences", issueNumber: "52")
    let chapter = ComicMetadata(series: "Berserk", issueTitle: "Chapter 5", issueNumber: "5")
    #expect(issue.volumeNumber() == nil)
    #expect(issue.ownIssueTitle() == "Issue #52 - Natural Consequences")
    #expect(chapter.ownIssueTitle() == "Chapter 5")
    #expect(isGeneratedComicVolumeTitle("Issue v2"))
    #expect(!isGeneratedComicVolumeTitle("Chapter 5"))
    #expect(
      ComicMetadata(issueTitle: "The Beginning", issueNumber: "v1").ownIssueTitle()
        == "The Beginning")
  }
  @Test("the library subtitle names the volume")
  func case4() throws {
    let item = ReadableItem(
      id: "kavita:item:1", sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: "1",
      title: "Chapter v1", format: .CBZ,
      comicMetadata: ComicMetadata(
        series: "Goodbye, Eri", issueTitle: "Chapter v1", issueNumber: "v1"))
    #expect(item.libraryPrimaryText() == "Goodbye, Eri")
    #expect(item.librarySecondaryText() == "Volume 1")
    #expect(item.libraryDisplayLabel() == "Goodbye, Eri: Volume 1")
  }
}
