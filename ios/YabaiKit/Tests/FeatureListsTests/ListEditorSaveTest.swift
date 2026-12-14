import CoreModel
import Testing
@testable import FeatureLists

@MainActor struct ListEditorSaveTest {
  let draft = UserListDraft(
    listId: "server:1", name: "Reading", description: "", order: .Custom,
    itemIds: ["two", "one"], removedItemIds: ["removed"], kind: .ServerReadingList)

  @Test func failedSaveKeepsOrderAndRemovalsUntilRetry() throws {
    let state = ListsRouteState(openListId: draft.listId)
    state.editDraft = draft
    let request = try #require(state.beginSave())
    #expect(state.beginSave() == nil)
    state.finishSave(request, succeeded: false)
    #expect(!state.saving)
    #expect(state.editDraft == draft)
    let retry = try #require(state.beginSave())
    state.finishSave(request, succeeded: true)
    #expect(state.saving)
    state.finishSave(retry, succeeded: true)
    #expect(!state.isEditing)
    #expect(state.openListId == draft.listId)
  }

  @Test func lateReplyDoesNotCloseReopenedDraft() throws {
    let state = ListsRouteState()
    state.editDraft = draft
    let first = try #require(state.beginSave())
    #expect(state.back())
    state.editDraft = draft
    state.finishSave(first, succeeded: true)
    #expect(state.editDraft == draft)
    #expect(!state.saving)
  }

  @Test func failedCreateKeepsDialogAndCancelInvalidatesReply() throws {
    let state = ListsRouteState()
    state.isNewListOpen = true
    let first = try #require(state.beginSave())
    state.finishSave(first, succeeded: false)
    #expect(state.isNewListOpen)
    let retry = try #require(state.beginSave())
    state.isNewListOpen = false
    state.finishSave(retry, succeeded: true, createdId: "late")
    #expect(state.openListId == nil)
    #expect(!state.saving)
  }

  @Test func onlySuccessfulSmartCreationOpensNewList() throws {
    let state = ListsRouteState()
    let smart = SmartListDraft(name: "New shelf", onServer: .GRIMMORY)
    state.smartDraft = smart
    let first = try #require(state.beginSave())
    state.finishSave(first, succeeded: false)
    #expect(state.smartDraft == smart)
    #expect(state.openListId == nil)
    let retry = try #require(state.beginSave())
    state.finishSave(retry, succeeded: true, createdId: "shelf")
    #expect(state.smartDraft == nil)
    #expect(state.openListId == "shelf")
  }
}
