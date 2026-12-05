import XCTest
@testable import FormaCore

final class SnapshotSyncTests: XCTestCase {
  func testFirstContactAndOneSidedChanges() {
    var common = AppState()
    common.onboarded = true
    var edit = common
    edit.name = "Nuovo nome"
    XCTAssertEqual(SnapshotDecision.compare(local: common, remote: nil, baseline: nil), .upload)
    XCTAssertEqual(SnapshotDecision.compare(local: common, remote: edit, baseline: nil), .conflict)
    XCTAssertEqual(SnapshotDecision.compare(local: common, remote: edit, baseline: common), .download)
    XCTAssertEqual(SnapshotDecision.compare(local: edit, remote: common, baseline: common), .upload)
    XCTAssertEqual(SnapshotDecision.compare(local: edit, remote: edit, baseline: common), .current)
  }

  func testNewDeviceDownloadsWithoutUploadingEmptyState() {
    let fresh = AppState()
    var remote = AppState()
    remote.onboarded = true
    XCTAssertEqual(SnapshotDecision.compare(local: fresh, remote: nil, baseline: nil), .current)
    XCTAssertEqual(SnapshotDecision.compare(local: fresh, remote: remote, baseline: nil), .download)
    var priorData = fresh
    priorData.body = [BodyEntry(date: .now, kg: 73)]
    XCTAssertEqual(SnapshotDecision.compare(local: priorData, remote: remote, baseline: nil), .conflict)
  }

  func testDifferentEditsAndRemovedRemoteRequireAChoice() {
    let common = AppState()
    var local = common
    local.favorites.insert("A")
    var remote = common
    remote.favorites.insert("B")
    XCTAssertEqual(SnapshotDecision.compare(local: local, remote: remote, baseline: common), .conflict)
    XCTAssertEqual(SnapshotDecision.compare(local: local, remote: nil, baseline: common), .conflict)
  }

  func testIndependentStoreRowOrderingDoesNotCauseConflict() {
    var common = AppState()
    common.body = [BodyEntry(date: .now, kg: 73), BodyEntry(date: .now, kg: 72)]
    var reloaded = common
    reloaded.body.reverse()
    var remote = common
    remote.name = "Cambio"
    XCTAssertEqual(SnapshotDecision.compare(local: reloaded, remote: remote, baseline: common), .download)
  }
}
