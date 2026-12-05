import FormaCore
import Foundation
import WidgetKit
import OSLog

@MainActor enum WidgetSnapshotPublisher {
  private static let log = Logger(subsystem: "it.giacomo.Forma", category: "Widget")

  static func publish(_ state: AppState) {
    #if DEBUG
      if ProcessInfo.processInfo.arguments.contains("--uitesting") { return }
    #endif
    guard let directory = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: WidgetSnapshot.appGroup)
    else { return }
    let file = directory.appendingPathComponent(WidgetSnapshot.filename)
    do {
      if let snapshot = state.widgetSnapshot(on: LocalDay(.now)) {
        if let data = try? Data(contentsOf: file),
          let existing = try? JSONDecoder().decode(WidgetSnapshot.self, from: data),
          existing == snapshot
        { return }
        try JSONEncoder().encode(snapshot).write(to: file, options: [.atomic, .completeFileProtection])
        var protectedFile = file
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try protectedFile.setResourceValues(attributes)
      } else if FileManager.default.fileExists(atPath: file.path) {
        try FileManager.default.removeItem(at: file)
      } else {
        return
      }
      WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    } catch {
      log.error("Aggiornamento widget non riuscito: \(error.localizedDescription, privacy: .private)")
    }
  }
}
