import AppIntents
import CoreLocation
import SwiftUI
import WidgetKit

struct TransitStop: Decodable {
    let id: String
    let name: String
    let lat: Double?
    let lon: Double?
    let url: URL

    static let all: [TransitStop] = {
        guard let file = Bundle.main.url(forResource: "stations", withExtension: "json"),
              let data = try? Data(contentsOf: file) else { return [] }
        return (try? JSONDecoder().decode([TransitStop].self, from: data)) ?? []
    }()

    static func closest(_ location: CLLocation?) -> TransitStop? {
        let data = UserDefaults(suiteName: "group.de.tum.tca-widget")?.string(forKey: "departureStations")
        let settings = data.flatMap { try? JSONDecoder().decode(Choices.self, from: Data($0.utf8)) }
        let nearest = location.flatMap { position in
            all.compactMap { stop -> (String, Double)? in
                guard let lat = stop.lat, let lon = stop.lon else { return nil }
                return (stop.id, position.distance(from: CLLocation(latitude: lat, longitude: lon)))
            }.min { $0.1 < $1.1 }?.0
        }
        let campus = nearest ?? settings?.closest ?? "1000460"
        let selected = settings?.choices[campus] ?? campus
        return all.first { $0.id == selected } ?? all.first { $0.id == campus }
    }

    private struct Choices: Decodable {
        let closest: String
        let choices: [String: String]
    }
}

struct DepartureSettings: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Departures"
    @Parameter(title: "Station")
    var station: StationOption?
}

struct StationOption: AppEntity {
    let id: String
    let name: String
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Station"
    static let defaultQuery = StopOptions()
    static let closest = StationOption(id: "closest", name: String(localized: "Closest"))

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct StopOptions: EntityQuery {
    func suggestedEntities() async throws -> [StationOption] {
        [.closest] + TransitStop.all.map { StationOption(id: $0.id, name: $0.name) }
    }
    func entities(for identifiers: [String]) async throws -> [StationOption] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }
    func defaultResult() async -> StationOption? { .closest }
}

// WidgetKit grants temporary location access while the widget is visible.
@MainActor
private final class WidgetLocation: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    func current() async -> CLLocation? {
        guard manager.isAuthorizedForWidgetUpdates else { return nil }
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { self.finish(nil) }
        }
    }

    private func finish(_ location: CLLocation?) {
        continuation?.resume(returning: location ?? manager.location)
        continuation = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in finish(locations.last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in finish(nil) }
    }
}

struct Trip {
    let line: String
    let destination: String
    let time: Date

    static let berlin = TimeZone(identifier: "Europe/Berlin")!

    static func parse(_ data: Data) throws -> [Trip] {
        typealias Object = [String: Any]
        let root = try JSONSerialization.jsonObject(with: data) as? Object
        let list = root?["departureList"]
        let value = (list as? Object)?["departure"] ?? list
        guard let value else { throw URLError(.cannotParseResponse) }
        let rows = value as? [Any] ?? [value]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = berlin
        func date(_ object: Any?) -> Date? {
            guard let fields = object as? Object else { return nil }
            let parts = ["year", "month", "day", "hour", "minute"].compactMap { key in
                fields[key].flatMap { Int(String(describing: $0)) }
            }
            guard parts.count == 5 else { return nil }
            return calendar.date(from: DateComponents(year: parts[0], month: parts[1],
                                                      day: parts[2], hour: parts[3], minute: parts[4]))
        }
        return rows.compactMap { item -> Trip? in
            guard let row = item as? Object, let service = row["servingLine"] as? Object,
                  let line = service["number"] as? String, let direction = service["direction"] as? String,
                  let time = date(row["realDateTime"]) ?? date(row["dateTime"]) else { return nil }
            return Trip(line: line, destination: direction, time: time)
        }.sorted { $0.time < $1.time }
    }
}

private struct Board {
    let name: String
    let trips: [Trip]?

    static func load(_ stop: TransitStop) async -> Board {
        do {
            let request = URLRequest(url: stop.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            return Board(name: stop.name, trips: try Trip.parse(data))
        } catch {
            return Board(name: stop.name, trips: nil)
        }
    }
}

private struct DepartureEntry: TimelineEntry {
    let date: Date
    let board: Board
}

private struct DepartureProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DepartureEntry {
        DepartureEntry(date: .now, board: Board(name: "Forschungszentrum", trips: [
            Trip(line: "U6", destination: "Klinikum Großhadern", time: .now.addingTimeInterval(300)),
            Trip(line: "X98", destination: "Allianz Arena", time: .now.addingTimeInterval(600))
        ]))
    }

    func snapshot(for configuration: DepartureSettings, in context: Context) async -> DepartureEntry {
        if context.isPreview { return placeholder(in: context) }
        return await load(configuration)
    }

    private func load(_ settings: DepartureSettings) async -> DepartureEntry {
        var stop = TransitStop.all.first { $0.id == settings.station?.id }
        if stop == nil {
            stop = await TransitStop.closest(WidgetLocation().current())
        }
        guard let stop else { return DepartureEntry(date: .now, board: Board(name: "Campus", trips: nil)) }
        let board = await Board.load(stop)
        return DepartureEntry(date: .now, board: board)
    }

    func timeline(for configuration: DepartureSettings, in context: Context) async -> Timeline<DepartureEntry> {
        let entry = await load(configuration)
        // Advance the board locally even if WidgetKit defers the network refresh.
        let changes = (entry.board.trips ?? []).map { $0.time.addingTimeInterval(60) }
        let dates = Set(changes.filter { $0 > entry.date }).sorted()
        let entries = [entry] + dates.map { DepartureEntry(date: $0, board: entry.board) }
        return Timeline(entries: entries, policy: .after(entry.date.addingTimeInterval(900)))
    }
}

private struct DepartureContent: View {
    let entry: DepartureEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            let board = entry.board
            Label(board.name, systemImage: "tram.fill").font(.subheadline.bold()).foregroundStyle(.blue).lineLimit(1)
            let trips = (board.trips ?? []).filter { $0.time.addingTimeInterval(60) > entry.date }
            if board.trips == nil {
                Text("Departures unavailable")
            } else if trips.isEmpty {
                Text("No upcoming departures")
            }
            let count = family == .systemLarge ? 10 : 4
            ForEach(Array(trips.prefix(count).enumerated()), id: \.offset) { _, trip in
                HStack {
                    Text(trip.line).bold().frame(minWidth: 36, alignment: .leading)
                    Text(trip.destination).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(trip.time, style: .time).monospacedDigit().bold()
                        .environment(\.timeZone, Trip.berlin)
                }
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.background, for: .widget)
    }
}

struct DeparturesWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DeparturesWidget", intent: DepartureSettings.self,
                               provider: DepartureProvider()) { entry in
            DepartureContent(entry: entry)
        }
        .supportedFamilies([.systemMedium, .systemLarge])
        .configurationDisplayName("Departures")
        .description("See departures from the closest campus or a station you choose.")
    }
}
