import SwiftUI
import WidgetKit

private struct TodayEntry: TimelineEntry {
  var date: Date
  var snapshot: WidgetSnapshot?
}

private struct TodayProvider: TimelineProvider {
  func placeholder(in context: Context) -> TodayEntry {
    TodayEntry(date: .now, snapshot: WidgetSnapshot(
      day: "", energy: 850, energyPartial: false, energyGoal: 2200, water: 750, waterGoal: 2000))
  }

  func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : current(at: .now))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
    let now = Date()
    let midnight = Calendar.current.dateInterval(of: .day, for: now)!.end
    completion(Timeline(entries: [current(at: now), TodayEntry(date: midnight, snapshot: nil)],
                        policy: .after(midnight)))
  }

  private func current(at date: Date) -> TodayEntry {
    guard let directory = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: WidgetSnapshot.appGroup),
      let bytes = try? Data(contentsOf: directory.appendingPathComponent(WidgetSnapshot.filename)),
      let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: bytes),
      snapshot.matches(date)
    else { return TodayEntry(date: date, snapshot: nil) }
    return TodayEntry(date: date, snapshot: snapshot)
  }
}

private struct TodayWidgetContent: View {
  let entry: TodayEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label("Forma · Oggi", systemImage: "leaf.fill")
        .font(.caption.bold()).foregroundStyle(.secondary)
      if let snapshot = entry.snapshot {
        Spacer(minLength: 0)
        Text(snapshot.energy.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—")
          .font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit()
        Text(snapshot.energyPartial ? "kcal · parziali" : "di \(rounded(snapshot.energyGoal)) kcal")
          .font(.caption)
        ProgressView(value: min(max(0, snapshot.energy ?? 0), snapshot.energyGoal),
                     total: snapshot.energyGoal).tint(.green).accessibilityHidden(true)
        Spacer(minLength: 0)
        Label("\(rounded(snapshot.water)) ml", systemImage: "drop.fill")
          .font(.subheadline.weight(.semibold))
          .accessibilityLabel("Acqua, \(rounded(snapshot.water)) millilitri")
      } else {
        Spacer(minLength: 0)
        Text("Apri Forma").font(.headline)
        Text("Aggiorna il riepilogo di oggi.").font(.caption).foregroundStyle(.secondary)
        Spacer(minLength: 0)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .privacySensitive()
    .containerBackground(for: .widget) { Color(uiColor: .secondarySystemGroupedBackground) }
  }

  private func rounded(_ value: Double) -> String {
    value.formatted(.number.precision(.fractionLength(0)))
  }
}

@main
struct FormaTodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: WidgetSnapshot.kind, provider: TodayProvider()) { entry in
      TodayWidgetContent(entry: entry)
    }
    .configurationDisplayName("Oggi con Forma")
    .description("Energia e acqua registrate oggi.")
    .supportedFamilies([.systemSmall])
  }
}
