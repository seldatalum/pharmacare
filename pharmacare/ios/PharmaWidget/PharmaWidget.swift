import WidgetKit
import SwiftUI

struct Summary: TimelineEntry {
  let date: Date
  let counts: [String: Any]?
}
struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Summary { Summary(date: Date(), counts: nil) }
  func entry() -> Summary {
    let date = Date()
    let suffix = ".PharmaWidget"
    guard let bundle = Bundle.main.bundleIdentifier, bundle.hasSuffix(suffix) else {
      return Summary(date: date, counts: nil)
    }
    let group = "group." + String(bundle.dropLast(suffix.count)) + ".care"
    guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else {
      return Summary(date: date, counts: nil)
    }
    let data = UserDefaults(suiteName: group)?.dictionary(forKey: "summary")
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return Summary(date: date, counts: (data?["day"] as? String) == f.string(from: date) ? data : nil)
  }
  func getSnapshot(in context: Context, completion: @escaping (Summary) -> Void) { completion(context.isPreview ? placeholder(in: context) : entry()) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Summary>) -> Void) {
    let current = entry()
    let midnight = Calendar.current.dateInterval(of: .day, for: current.date)?.end ?? current.date.addingTimeInterval(3600)
    completion(Timeline(entries: [current, Summary(date: midnight, counts: nil)], policy: .after(midnight)))
  }
}
struct SummaryView: View {
  let value: Summary
  var background: some View {
    LinearGradient(colors: [Color(red:0.23,green:0.15,blue:0.55),Color(red:0.03,green:0.33,blue:0.51)],startPoint:.topLeading,endPoint:.bottomTrailing)
  }
  var content: some View {
    VStack(alignment:.leading,spacing:7) {
      Label("PharmaCare", systemImage:"cross.case.fill").font(.caption.bold())
      if let data = value.counts {
        let n = data["taken"] as? Int ?? 0
        let total = data["total"] as? Int ?? 0
        Text("\(n) / \(total)").font(.title.bold())
        ProgressView(value: Double(n), total: Double(max(1,total))).tint(.mint)
        Text((data["en"] as? Bool == true) ? "Today · recorded" : "Bugün · kayıtlı").font(.caption2)
      } else {
        Text("Planı aç · Open").font(.footnote)
        Text("Profil → Widget").font(.footnote)
      }
    }.foregroundColor(.white).privacySensitive()
  }
  @ViewBuilder var body: some View {
    if #available(iOSApplicationExtension 17.0, *) {
      content.containerBackground(for:.widget) { background }
    } else {
      content.padding().frame(maxWidth:.infinity,maxHeight:.infinity).background(background)
    }
  }
}
@main
struct PharmaWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind:"PharmaSummary",provider:Provider()) { entry in SummaryView(value:entry) }
      .configurationDisplayName("PharmaCare").description("Bugünün özeti • Today").supportedFamilies([.systemSmall,.systemMedium])
  }
}
