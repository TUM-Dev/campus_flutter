//
//  CalendarWidgetContent.swift
//  CalendarWidgetExtension
//
//  Created by Jakob Körber on 08.03.24.
//

import SwiftUI
import WidgetKit

struct CalendarWidgetContent: View {
    @Environment(\.colorScheme) var colorScheme
    
    var availableItems: Int
    var widgetFamily: WidgetFamily
    var events: [Date: [CalendarEntry]] = [:]
    let updatedAt: Date?
    let examsOnly: Bool
    let isStale: Bool
    
    init(entry: CalendarWidgetEntry, examsOnly: Bool) {
        self.examsOnly = examsOnly
        self.isStale = entry.expiresAt <= .now
        self.widgetFamily = entry.size
        self.updatedAt = entry.updatedAt
        self.availableItems = CalendarWidgetContent.getAvailableItems(widgetFamily: entry.size)
        self.events = CalendarWidgetContent.groupEntriesByDate(entries: Array(entry.entries.prefix(availableItems)))
    }
    
    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(widgetFamily == .systemSmall ? "MMMM d" : "MMMM d, yyyy")
        return formatter
    }
    
    var body: some View {
        VStack {
            HStack {
                (examsOnly ? Text("Exam countdown") : Text(dateFormatter.string(from: Date())))
                    .fontWeight(.semibold)
                    .font(.callout)
                Spacer()
                if let age = updatedAt?.timeAgo {
                    Text("\(age) ago").font(.footnote)
                } else if updatedAt != nil {
                    Text("moments ago").font(.footnote)
                }
            }
            .padding(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
            .widgetAccentable(false)
            
            if updatedAt == nil || isStale {
                Spacer()
                (isStale
                    ? Text("This widget was last updated over 2 weeks ago.\nOpen the application to update the data")
                    : Text("Open the application to update the widget"))
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding()
            } else if events.isEmpty {
                Spacer()
                (examsOnly ? Text("No upcoming exams") : Text("No lectures planned :)"))
                    .font(.footnote)
                    .padding()
            } else {
                ForEach(events.keys.sorted(), id: \.self) { eventDate in
                    ForEach((events[eventDate] ?? []).indices, id: \.self) { eventIndex in
                        let event = events[eventDate]![eventIndex]
                        CalendarEventView(
                            event: event, color: event.eventColor, isFirst: eventIndex == 0,
                            daysLeft: examsOnly ? event.daysUntilStart(from: .now) : nil
                        )
                        .calendarWidgetContentPadding()
                    }
                }
            }
            Spacer()
        }
    }
    
    static func groupEntriesByDate(entries: [CalendarEntry]) -> [Date: [CalendarEntry]] {
        var groupedEntries: [Date: [CalendarEntry]] = [:]
        
        for entry in entries {
            let calendar = Calendar.current
            let startDateComponents = calendar.dateComponents([.year, .month, .day], from: entry.startDate)
            if let startDate = calendar.date(from: startDateComponents) {
                if var entriesForDate = groupedEntries[startDate] {
                    entriesForDate.append(entry)
                    groupedEntries[startDate] = entriesForDate
                } else {
                    groupedEntries[startDate] = [entry]
                }
            }
        }
        return groupedEntries
    }
    
    static func getAvailableItems(widgetFamily: WidgetFamily) -> Int {
        switch widgetFamily {
        case .systemSmall, .systemMedium:
            return 2
        case .systemLarge, .systemExtraLarge:
            return 5
        default:
            return 2
        }
    }
}

extension View {
    func calendarWidgetContentPadding() -> some View {
        modifier(CalendarWidgetContentPadding())
    }
}

struct CalendarWidgetContentPadding: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .padding(.init(top: 0, leading: 0, bottom: 1, trailing: 0))
        } else {
            content
        }
    }
}
