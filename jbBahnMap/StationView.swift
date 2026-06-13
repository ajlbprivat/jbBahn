//
//  StationView.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 18.02.24.
//

import SwiftUI

struct TrainView: View {
    let text: String
    let color: Color
    var body: some View {
        Text(text.uppercased())
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .padding(.vertical, 2)
            .padding(.horizontal, 5)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .lineLimit(1)
    }
}

struct LineRowView: View, Hashable {
    let line: String
    let color: Color
    let dest_station_name: String
    var platform_a: String? = nil
    let platform_d: String
    var body: some View {
        HStack {
            HStack {
                TrainView(text: line, color: color)
                Image(systemName: "arrowtriangle.right.fill")
                Text(dest_station_name)
            }
            Spacer()
            HStack {
                Text("Gleis")
                HStack(spacing: 3) {
                    if let platform_a = platform_a {
                        Text(platform_a == "" ? "?" : platform_a)
                        Image(systemName: "arrow.right").imageScale(.small)
                    }
                    Text(platform_d == "" ? "?" : platform_d)
                }
            }
        }
    }
}

struct StopRowView: View, Hashable {
    static func == (lhs: StopRowView, rhs: StopRowView) -> Bool {
        lhs.stationId == rhs.stationId
    }
    func hash(into hasher: inout Hasher) {
        hasher.combine(stationId)
    }
    
    let stationName: String
    let time: String
    let stationId: String
    let onStationsLocate: ([String]) -> ()
    var body: some View {
        HStack {
            Text(stationName)
            Spacer()
            Text(time)
            Button(action: { onStationsLocate([stationId]) }) {
                Image(systemName: "mappin.and.ellipse")
            }
//            .buttonStyle(PlainButtonStyle())
        }
    }
}

func getName(_ station: String, _ stationInfo: [String: StationInfoStation]) -> String {
    return stationInfo[station]?.name ?? "UnknownUnknown"
}

func getTime(_ date: String) -> String {
    if date.count == 10 {
        let time = date.suffix(4)
        return "\(time.prefix(2)):\(time.suffix(2))"
    }
    return "XX:XX"
}

func routesToRows(routeStops: [RouteStop], stationInfo: [String: StationInfoStation], onStationsLocate: @escaping ([String]) -> ()) -> [(LineRowView, [StopRowView])] {
    var rows: [(LineRowView, [StopRowView])] = []
    let len = routeStops.count
    var i = 0
    while i < len {
        let stop = routeStops[i]
        let platform_a = i == 0 ? nil : routeStops[i - 1].platform_a
        let lineRow = LineRowView(line: stop.line, color: getTransportColor(stop.train_type), dest_station_name: getName(stop.dest_station, stationInfo), platform_a: platform_a, platform_d: stop.platform_d)
        var stopRows = [StopRowView(stationName: getName(stop.station_d, stationInfo), time: getTime(stop.time_d), stationId: stop.station_d, onStationsLocate: onStationsLocate)]
        let current_trip = stop.trip_id
        while i < len && routeStops[i].trip_id == current_trip {
            let stop = routeStops[i]
            stopRows.append(StopRowView(stationName: getName(stop.station_a, stationInfo), time: getTime(stop.time_a), stationId: stop.station_a, onStationsLocate: onStationsLocate))
            i += 1
        }
        rows.append((lineRow, stopRows))
    }
    return rows
}

func getMinutesFromTime(_ time: String) -> Int {
    if time.count == 5, let hours = Int(time.prefix(2)), let minutes = Int(time.suffix(2)) {
        return hours * 60 + minutes
    }
    return 0
}

func calculateTimeDifference(_ time1: String, _ time2: String) -> String {
    // watch out for negative time (einfach +60)
    var differenceMinutes = getMinutesFromTime(time2) - getMinutesFromTime(time1)
    if differenceMinutes < 0 {
        differenceMinutes += 24 * 60
    }
    let hours: Int = differenceMinutes / 60
    let minutes: Int = differenceMinutes % 60
    let hoursString: String = hours < 10 ? "0\(hours)" : "\(hours)"
    let minutesString: String = minutes < 10 ? "0\(minutes)" : "\(minutes)"
    return "\(hoursString):\(minutesString)"
}

struct StationView: View {
    let station: String
    let onDismiss: () -> ()
    let onRoute: () -> ()
    let rows: [(LineRowView, [StopRowView])]
    let stationInfo: [String: StationInfoStation]
    let routeStops: [RouteStop]
    let onStationsLocate: ([String]) -> ()
    @State var expandedRows: [Bool]
    init(station: String, onDismiss: @escaping () -> Void, onRoute: @escaping () -> Void, onStationsLocate: @escaping ([String]) -> (), routeStops: [RouteStop], stationInfo: [String: StationInfoStation]) {
        self.station = station
        self.onDismiss = onDismiss
        self.onRoute = onRoute
        self.onStationsLocate = onStationsLocate
        self.rows = routesToRows(routeStops: routeStops, stationInfo: stationInfo, onStationsLocate: onStationsLocate)
        self.stationInfo = stationInfo
        self.routeStops = routeStops
        self.expandedRows = Array(repeating: false, count: rows.count)
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(Array(rows.enumerated()), id: \.0) { (lineRowIndex, arg1) in
                        let (lineRow, stopRows) = arg1
                        Button(action: {expandedRows[lineRowIndex].toggle()}) {
                            lineRow
                        }
                        .buttonStyle(PlainButtonStyle())
                        HStack {
                            Divider()
                                .frame(width: 4)
                                .overlay(lineRow.color)
                                .padding(.leading, 10)
                            VStack {
                                if stopRows.count > 1, let stopFirst = stopRows.first, let stopLast = stopRows.last {
                                    stopFirst
                                    if expandedRows[lineRowIndex] {
                                        ForEach(stopRows[1..<stopRows.count-1], id: \.self) { stopRow in
                                            stopRow
                                        }
                                    }
                                    else if stopRows.count > 2 {
                                        HStack {
                                            Button(action: {expandedRows[lineRowIndex] = true}) {
                                                Text("\(stopRows.count - 1) Stationen")
                                                Spacer()
                                                Text(calculateTimeDifference(stopFirst.time, stopLast.time))
                                                Button(action: { onStationsLocate([stopFirst.stationId, stopLast.stationId]) }) {
                                                    Image(systemName: "mappin.and.ellipse")
                                                }
                                            }
                                        }
                                    }
                                    stopLast
                                }
                                else {
                                    Text("Error")
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack {
                        Text(getName(station, stationInfo))
                            .font(.title)
                            .fontWeight(.bold)
                            .minimumScaleFactor(0.01)
                        Spacer(minLength: 0)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 0) { // Adjust the spacing here
                        Spacer(minLength: 0)
                        Button(action: { onRoute() }) {
                            Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                                .font(.title3) // Adjust the font size here
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.gray)
                        }
                        Button(action: {
                            if routeStops.isEmpty {
                                onStationsLocate([station])
                            }
                            else {
                                onStationsLocate(routeStops.map { $0.station_d } + [station])
                            }
                        }) {
                            Image(systemName: "mappin.and.ellipse.circle.fill")
                                .font(.title3) // Adjust the font size here
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.gray)
                        }
                        Button(action: { onDismiss() }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3) // Adjust the font size here
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.gray)
                        }
                    }
                }
            }
        }
    }
}

struct StationViewTest: View {
    let routeStops = [
        RouteStop(
            line: "RE23",
            trip_id: "99",
            train_number: "xxx",
            time_a: "2403070957",
            train_type: "RE",
            station_a: "8089038",
            platform_a: "x1",
            station_d: "8089070",
            platform_d: "3",
            stop_index_d: "x",
            time_d: "2403070954",
            dest_station: "8010224",
            coords_d: [1.1, 1.1],
            coords_a: [1.1, 1.1]),
        RouteStop(
            line: "RE23",
            trip_id: "99",
            train_number: "xxx",
            time_a: "2403071003",
            train_type: "RE",
            station_a: "8011306",
            platform_a: "6",
            station_d: "8089038",
            platform_d: "x3",
            stop_index_d: "x",
            time_d: "2403070958",
            dest_station: "8010224",
            coords_d: [1.1, 1.1],
            coords_a: [1.1, 1.1]),
        RouteStop(
            line: "S7",
            trip_id: "4",
            train_number: "xxx",
            time_a: "2403071056",
            train_type: "S",
            station_a: "8011113",
            platform_a: "x4",
            station_d: "8089066",
            platform_d: "1",
            stop_index_d: "x",
            time_d: "2403071015",
            dest_station: "8089181",
            coords_d: [1.1, 1.1],
            coords_a: [1.1, 1.1]),
        RouteStop(
            line: "S7",
            trip_id: "4",
            train_number: "xxx",
            time_a: "2403071111",
            train_type: "S",
            station_a: "8089047",
            platform_a: "x6",
            station_d: "8011113",
            platform_d: "x5",
            stop_index_d: "x",
            time_d: "2403071058",
            dest_station: "8089181",
            coords_d: [1.1, 1.1],
            coords_a: [1.1, 1.1])
    ]
    @State private var stationInfo: [String: StationInfoStation] = [
        "8089070": StationInfoStation(name: "Berlin-Lichtenrade", meta: ["8089070"], parent: "8089070", coords: []),
        "8089038": StationInfoStation(name: "Berlin Schichauweg", meta: ["8089038"], parent: "8089038", coords: []),
        "8011306": StationInfoStation(name: "Berlin Friedrichstraße", meta: ["8089066", "8011306"], parent: "8011306", coords: []),
        "8089066": StationInfoStation(name: "Berlin Friedrichstraße (S)", meta: ["8089066", "8011306"], parent: "8089066", coords: []),
        "8089047": StationInfoStation(name: "Berlin Westkreuz", meta: ["8089047"], parent: "8089047", coords: []),
        "8011113": StationInfoStation(name: "Berlin Südkreuz", meta: ["8089073", "8089067", "8011113"], parent: "8011113", coords: []),
        "8010224": StationInfoStation(name: "Magdeburg Hbf", meta: ["8089178", "8010224"], parent: "8010224", coords: []),
        "8089181": StationInfoStation(name: "Erkner (S)", meta: ["8089181", "8013477"], parent: "8013477", coords: [])]
    var body: some View {
        StationView(station: "some Station", onDismiss: {}, onRoute: {}, onStationsLocate: { print($0) }, routeStops: routeStops, stationInfo: stationInfo)
    }
}

struct StationViewPreview: View {
    var body: some View {
        StationViewTest()
    }
}

#Preview {
    StationViewPreview()
}
