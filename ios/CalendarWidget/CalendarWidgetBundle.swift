//
//  CalendarWidgetBundle.swift
//  CalendarWidget
//
//  Created by Jakob Körber on 31.01.24.
//

import WidgetKit
import SwiftUI

@main
struct CalendarWidgetBundle: WidgetBundle {
    var body: some Widget {
        CalendarWidget()
        CalendarWidget(examsOnly: true)
    }
}
