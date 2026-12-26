//
//  CalendarEntry.swift
//  Runner
//
//  Created by Jakob Körber on 31.01.24.
//

import Foundation
import SwiftUI

struct CalendarEntry: Codable, Identifiable {
    let id: String
    let title: String
    let status: String
    let startDate: Date
    let endDate: Date
    let location: [String]
    let color: Int?
    var isExam: Bool?
    
    enum CodingKeys: String, CodingKey {
        case id = "nr"
        case startDate = "dtstart"
        case endDate = "dtend"
        case title, location, status, color, isExam
    }
    
    var eventColor: Color {
        return color == nil ? .accent : Color(argb: UInt32(color!))
    }

    func daysUntilStart(from now: Date, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let examDay = calendar.startOfDay(for: startDate)
        return calendar.dateComponents([.day], from: today, to: examDay).day ?? 0
    }
}
