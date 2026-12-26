//
//  CalendarWidget.swift
//  CalendarWidget
//
//  Created by Jakob Körber on 30.01.24.
//

import WidgetKit
import SwiftUI

struct Provider: TimelineProvider {
    let examsOnly: Bool

    func placeholder(in context: Context) -> CalendarWidgetEntry {
        let secondDate = Calendar.current.date(byAdding: .day, value: examsOnly ? 3 : 0, to: .now) ?? .now
        return CalendarWidgetEntry(
            updatedAt: .now,
            entries: [
                CalendarEntry(id: "0", title: "Lineare Algebra für Informatik", status: "Test", startDate: Date.now, endDate: Date.now, location: ["Galileo Audimax"], color: nil),
                CalendarEntry(id: "1", title: "Einführung in die Buchführung", status: "Test", startDate: secondDate, endDate: secondDate, location: ["Audimax"], color: nil)
            ],
            size: context.family
        )
    }
    
    func getSnapshot(in context: Context, completion: @escaping (CalendarWidgetEntry) -> ()) {
        if context.isPreview{
            let entry = placeholder(in: context)
            completion(entry)
        } else {
            let userDefaults = UserDefaults(suiteName: "group.de.tum.tca-widget")
            let calendarJson = userDefaults?.string(forKey: "calendar") ?? ""
            let calendarSaved = userDefaults?.string(forKey: "calendar_save")
            let data = Data(calendarJson.utf8)
            do {
                let decoder = JSONDecoder()
                let dateFormatter = DateFormatter()
                dateFormatter.locale = Locale(identifier: "en_US_POSIX")
                dateFormatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
                decoder.dateDecodingStrategy = .formatted(dateFormatter)
                let now = Date()
                let entries = try decoder.decode([CalendarEntry].self, from: data).filter {
                    examsOnly ? $0.isExam == true && $0.startDate > now : $0.endDate > now
                }
                let entry = CalendarWidgetEntry(
                    updatedAt: dateFormatter.date(from: calendarSaved ?? ""),
                    entries: entries,
                    size: context.family
                )
                completion(entry)
            } catch {
                completion(Entry(updatedAt: nil, entries: [], size: context.family))
            }
        }
    }
    
    func getTimeline(in context: Context, completion: @escaping (Timeline<CalendarWidgetEntry>) -> ()) {
        getSnapshot(in: context) { (entry) in
            var policy: TimelineReloadPolicy = examsOnly ? .never : .atEnd
            if examsOnly, entry.expiresAt > .now, let nextExam = entry.entries.first,
               let midnight = Calendar.current.dateInterval(of: .day, for: .now)?.end {
                policy = .after(min(midnight, nextExam.startDate, entry.expiresAt))
            }
            completion(Timeline(entries: [entry], policy: policy))
        }
    }
}

struct CalendarWidget: Widget {
    var examsOnly = false
    var kind: String { examsOnly ? "ExamCountdownWidget" : "CalendarWidget" }
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider(examsOnly: examsOnly)) { entry in
            let content = CalendarWidgetContent(entry: entry, examsOnly: examsOnly)
                .widgetURL(URL(string: "tumCampusApp://message?homeWidget=calendar"))
            if #available(iOS 17.0, *) {
                content.containerBackground(Color.widgetBackground, for: .widget)
            } else {
                content.background()
            }
        }
        .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])
        .configurationDisplayName(examsOnly ? Text("Exam countdown") : Text("Calendar Widget"))
        .description(examsOnly ? Text("Days until your next exams.") : Text("An Overview About Your Upcoming Events."))
    }
}

#Preview(as: .systemMedium) {
    CalendarWidget()
} timeline: {
    CalendarWidgetEntry(
        updatedAt: .now,
        entries: [
            CalendarEntry(id: "3", title: "Lineare Algebra für Informatik", status: "Test", startDate: Date.now, endDate: Date.now, location: ["Galileo Audimax"], color: nil),
            CalendarEntry(id: "4", title: "Einführung in die Buchführung", status: "Test", startDate: Date.now, endDate: Date.now, location: ["Audimax"], color: nil),
            CalendarEntry(id: "5", title: "Lineare Algebra für Informatik", status: "Test", startDate: Date.now, endDate: Date.now, location: ["Galileo Audimax"], color: nil),
            CalendarEntry(id: "1", title: "Lineare Algebra für Informatik", status: "Test", startDate: Date.now.addingTimeInterval(84_600), endDate: Date.now.addingTimeInterval(84_600), location: ["Galileo Audimax"], color: nil),
            CalendarEntry(id: "2", title: "Einführung in die Buchführung", status: "Test", startDate: Date.now.addingTimeInterval(84_600), endDate: Date.now.addingTimeInterval(84_600), location: ["Audimax"], color: nil)
        ],
        size: .systemMedium
    )
}
