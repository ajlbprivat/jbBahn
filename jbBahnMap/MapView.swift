//
//  MapView.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 18.02.24.
//

import SwiftUI
import MapKit
import CoreLocation

struct MarkerData<KeyType: Hashable>: Equatable, Identifiable {
    let id: KeyType
    let name: String
    let coordinate: CLLocationCoordinate2D
    let prevCoordinate: CLLocationCoordinate2D?
    let prevMarkerId: KeyType?
    var priority: Int
    let color: Color
    let markerSymbol: String
    let monogram: Bool
//    let transport: String?
    var routeSelected: Bool
    
    init(id: KeyType, name: String, coordinate: CLLocationCoordinate2D, prevCoordinate: CLLocationCoordinate2D? = nil, prevMarkerId: KeyType? = nil, priority: Int? = nil/*, color: Color? = nil*/, transport: String? = nil) {
        self.id = id
        self.name = name
        self.coordinate = coordinate
        self.prevMarkerId = prevMarkerId
        self.prevCoordinate = prevCoordinate
        self.priority = priority ?? 0
        self.routeSelected = false
//        self.color = .green
//        self.markerSymbol = "hi"
//        self.monogram = true
//        self.color = color ?? .primary
//        self.transport = transport
        
        if let transport = transport {
            self.color = getTransportColor(transport)
            switch transport.lowercased() {
            case "s": self.markerSymbol = "S"; self.monogram = true
//            case "bus": self.markerSymbol = "bus.fill"; self.monogram = false
            case "re", "rb": self.markerSymbol = "lightrail.fill"; self.monogram = false
            case "ic", "ice": self.markerSymbol = "train.side.front.car"; self.monogram = false
//            case "ic", "ice": self.markerSymbol = "lightrail.fill"; self.monogram = false
            case "": self.markerSymbol = "mappin"; self.monogram = false
            default: self.markerSymbol = String(transport.prefix(3)).uppercased(); self.monogram = true
            }
        }
        else {
            self.color = .transportOther
            self.markerSymbol = "mappin"
            self.monogram = false
        }
    }
    
    static func ==(lhs: MarkerData, rhs: MarkerData) -> Bool {
        lhs.id == rhs.id && lhs.routeSelected == rhs.routeSelected
    }
}

struct MapOverlayButtonView: View {
    let action: () -> ()
    let systemName: String
    var body: some View {
        Button(action: action) {
            ZStack {
                Image(systemName: "location").font(.system(size: 18, weight: .light))  // to make square
                    .opacity(0)
                    .padding(12)
                Image(systemName: systemName).font(.system(size: 18, weight: .regular))
            }
            .background(.thickMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 9))
        }
    }
}

let marker_display_limit = 30
let route_display_limit = 200
let move_animation_duration = 0.5
let default_location = CLLocationCoordinate2D(latitude: 52.387297, longitude: 13.396175)  // S-Bahnhof Lichtenrade
let default_distance = 2000.0
let default_heading = 0.0
let default_pitch = 0.0
let marker_edge_dist = 0.4  // how much percent border added for distance marker to screen edges

let default_camera = MapCamera(centerCoordinate: default_location, distance: default_distance, heading: default_heading, pitch: default_pitch)

struct MapView<KeyType: Hashable>: View {
    @Binding var allMarkers: [KeyType: MarkerData<KeyType>]
    @Binding var selectedMarkerId: KeyType?
    @Binding var centerOn: [KeyType]
    @Binding var buttonState: Bool
    @Binding var markersFinished: Bool
    @Binding var markersFailed: Bool
    var cameraCenterOffsetLatitude: Double = 0.0
    var cameraCenterOffsetLongitude: Double = 0.0
    @State private var visibleRegion: MKCoordinateRegion? = nil
    @State private var displayedMarkers: [KeyType: MarkerData<KeyType>] = [:]
    @State private var displayedRoutes: [KeyType: MarkerData<KeyType>] = [:]
    @State private var mapCameraPosition: MapCameraPosition = .camera(default_camera)
    @State private var mapCameraNew: MapCamera = default_camera
    @State private var updateCameraTrigger: Bool = false
    @State private var markersDisplayed: Bool = true
    
    private var selectedMarker: MarkerData<KeyType>? {
        if let markerId = selectedMarkerId {
            allMarkers[markerId]
        }
        else {
            nil
        }
    }
    
    @State private var locationManager = CLLocationManager()
    @Namespace var mapScope
    var body: some View {
        Map(position: $mapCameraPosition, selection: $selectedMarkerId, scope: mapScope) {
            if displayedMarkers.count <= marker_display_limit {
                ForEach(Array(displayedMarkers.values), id: \.id) { marker in
                    if markersDisplayed {
                        if marker.monogram {
                            Marker(marker.name, monogram: Text(marker.markerSymbol), coordinate: marker.coordinate)
                            .tag(marker.id)
                                .tint(marker.color)
                        }
                        else {
                            Marker(marker.name, systemImage: marker.markerSymbol, coordinate: marker.coordinate)
                            .tag(marker.id)
                                .tint(marker.color)
                        }
                    }
                }
                ForEach(Array(displayedRoutes.values), id: \.id) { marker in
                    if let prevCoordinate = marker.prevCoordinate {
                        MapPolyline(coordinates: [marker.coordinate, prevCoordinate])
                        .stroke((marker.routeSelected || selectedMarkerId == nil || selectedMarker?.prevCoordinate == nil) ? marker.color : marker.color.opacity(0.4), lineWidth: 5)
                    }
                }
            }
            UserAnnotation()
            // show visible region
//            if let visibleRegion1 = visibleRegion {
//                let region = visibleRegion1.span
//                let center = visibleRegion1.center
//                MapPolygon(coordinates: [
//                    CLLocationCoordinate2D(latitude: center.latitude - region.latitudeDelta / 2,
//                                           longitude: center.longitude - region.longitudeDelta / 2),
//                    CLLocationCoordinate2D(latitude: center.latitude - region.latitudeDelta / 2,
//                                           longitude: center.longitude + region.longitudeDelta / 2),
//                    CLLocationCoordinate2D(latitude: center.latitude + region.latitudeDelta / 2,
//                                           longitude: center.longitude + region.longitudeDelta / 2),
//                    CLLocationCoordinate2D(latitude: center.latitude + region.latitudeDelta / 2,
//                                           longitude: center.longitude - region.longitudeDelta / 2)
//                ])
//                .foregroundStyle(.green.opacity(0.5))
//            }
        }
        .mapStyle(.standard(elevation: .automatic, emphasis: .muted, pointsOfInterest: [], showsTraffic: false))
        .mapControls {
            MapScaleView()
        }
        .overlay(alignment: .topTrailing) {
            VStack(spacing: 10) {
                MapUserLocationButton(scope: mapScope)
                    .buttonBorderShape(.roundedRectangle)
                MapOverlayButtonView(action: {markersDisplayed.toggle()}, systemName: markersDisplayed ? "mappin" : "mappin.slash")
                MapOverlayButtonView(action: {buttonState.toggle()}, systemName: buttonState ? "map.fill" : "map")
                Text(String(allMarkers.count))
                    .frame(width: 40)
                    .lineLimit(1)
                    .foregroundStyle(markersFailed ? .red : (markersFinished ? .green : .yellow))
                    .minimumScaleFactor(0.01)
                MapCompass(scope: mapScope)
            }
            .padding(5)
        }
        .mapScope(mapScope)
        .mapCameraKeyframeAnimator(trigger: updateCameraTrigger) {camera in
            KeyframeTrack(\MapCamera.centerCoordinate) {
                CubicKeyframe(mapCameraNew.centerCoordinate, duration: move_animation_duration)
            }
            KeyframeTrack(\MapCamera.distance) {
                CubicKeyframe(mapCameraNew.distance, duration: move_animation_duration)
            }
            KeyframeTrack(\MapCamera.heading) {
                CubicKeyframe(mapCameraNew.heading, duration: move_animation_duration)
            }
            KeyframeTrack(\MapCamera.pitch) {
                CubicKeyframe(mapCameraNew.pitch, duration: move_animation_duration)
            }
        }
        .onMapCameraChange { context in
            visibleRegion = context.region
            updateDisplayed()
        }
        .onAppear {
            locationManager.requestWhenInUseAuthorization()
            if let location = locationManager.location {
                centerCameraOnPos(location.coordinate)
            }
            centerCameraOnId(selectedMarkerId)
        }
        .onChange(of: selectedMarkerId) {
            if let markerId = selectedMarkerId {
                if !isMarkerVisible(markerId: markerId) {
                    centerCameraOnId(selectedMarkerId)
                }
            }
            updateDisplayed()
        }
        .onChange(of: allMarkers) {
            DispatchQueue.global().async {
                updateDisplayed()
            }
        }
        .onChange(of: centerOn) {
            centerCameraOnIds(centerOn)
            centerOn = []
        }
    }
    
    func offsetPosition(position: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        return CLLocationCoordinate2D(latitude: position.latitude - cameraCenterOffsetLatitude, longitude: position.longitude - cameraCenterOffsetLongitude)
    }
    func centerCameraOnId(_ markerId: KeyType?) {
        if let markerIdUnwrapped = markerId, let position = allMarkers[markerIdUnwrapped]?.coordinate {
            centerCameraOnPos(offsetPosition(position: position))
        }
    }
    func centerCameraOnIds(_ markerIds: [KeyType]) {
        guard !markerIds.isEmpty else { return }
        if markerIds.count == 1, let marker = markerIds.first {
            centerCameraOnId(marker)
            return
        }
        // multiple markers
        var latitudes: [Double] = []
        var longitudes: [Double] = []
        var len = 0
        for markerId in markerIds {
            guard let position = allMarkers[markerId]?.coordinate else { continue }
            latitudes.append(position.latitude)
            longitudes.append(position.longitude)
            len += 1
        }
        guard len > 0, let mapAspectRatio = getAspectRatio() else { return }
        let coordinateMiddle = CLLocationCoordinate2D(latitude: latitudes.reduce(0.0, +) / Double(len), longitude: longitudes.reduce(0.0, +) / Double(len))
        let maxLatitudeDelta = (latitudes.map({ distanceBetween(point1: coordinateMiddle, latitude: $0) }).max() ?? 0.0)
        let maxLongitudeDelta = (longitudes.map({ distanceBetween(point1: coordinateMiddle, longitude: $0) }).max() ?? 0.0)
        var deltaV: Double
        if maxLatitudeDelta > maxLongitudeDelta * mapAspectRatio {
            deltaV = maxLatitudeDelta
        }
        else {
            deltaV = mapAspectRatio * maxLongitudeDelta / (1 - marker_edge_dist * (mapAspectRatio - 1))
        }
        let height = deltaV * (1 + marker_edge_dist)
        let distance = height * 405 / 100
        
        centerCameraOnPos(offsetPosition(position: coordinateMiddle), distance)
    }
    func distanceBetween(point1: CLLocationCoordinate2D, point2: CLLocationCoordinate2D) -> Double {
        return MKMapPoint(point1).distance(to: MKMapPoint(point2))
    }
    func distanceBetween(point1: CLLocationCoordinate2D, latitude: Double) -> Double {
        return distanceBetween(point1: point1, point2: CLLocationCoordinate2D(latitude: latitude, longitude: point1.longitude))
    }
    func distanceBetween(point1: CLLocationCoordinate2D, longitude: Double) -> Double {
        return distanceBetween(point1: point1, point2: CLLocationCoordinate2D(latitude: point1.latitude, longitude: longitude))
    }
    func getAspectRatio() -> Double? {
        guard let region = visibleRegion else { return nil }
        let pointLatitude1 = CLLocationCoordinate2D(latitude: region.center.latitude - region.span.latitudeDelta, longitude: region.center.longitude)
        let pointLatitude2 = CLLocationCoordinate2D(latitude: region.center.latitude + region.span.latitudeDelta, longitude: region.center.longitude)
        let pointLongitude1 = CLLocationCoordinate2D(latitude: region.center.latitude, longitude: region.center.longitude - region.span.longitudeDelta)
        let pointLongitude2 = CLLocationCoordinate2D(latitude: region.center.latitude, longitude: region.center.longitude + region.span.longitudeDelta)
        
        let latitudeDelta = distanceBetween(point1: pointLatitude1, point2: pointLatitude2)
        let longitudeDelta = distanceBetween(point1: pointLongitude1, point2: pointLongitude2)
        
        return latitudeDelta / longitudeDelta
    }
    func isCoordVisible(coord wrappedCoord: CLLocationCoordinate2D?) -> Bool {
        guard let coord = wrappedCoord, let region = visibleRegion else { return false }
        let latDelta = abs(region.center.latitude - coord.latitude)
        let lonDelta = abs(region.center.longitude - coord.longitude)
        return latDelta <= region.span.latitudeDelta / 2 && lonDelta <= region.span.longitudeDelta / 2
    }
    func isMarkerVisible(markerId: KeyType?) -> Bool {
        guard let markerIdUnwrapped = markerId, let marker = allMarkers[markerIdUnwrapped] else { return false }
        return isCoordVisible(coord: marker.coordinate)
    }
    
    func centerCameraOnPos(_ position: CLLocationCoordinate2D, _ dist: Double = default_distance) {
        mapCameraNew.centerCoordinate = position
        mapCameraNew.distance = dist
        mapCameraNew.heading = default_heading
        mapCameraNew.pitch = default_pitch
        updateCameraTrigger.toggle()
    }
    
    func updateDisplayed() {
        var displayedMarkersNew = Dictionary(uniqueKeysWithValues:
                                                allMarkers.lazy.filter { markerId, marker in
            isMarkerVisible(markerId: markerId) ||
            isCoordVisible(coord: marker.prevCoordinate) ||
            markerId == selectedMarkerId
        }
        )
        
        // update selected route priority
        if let markerId = selectedMarkerId {
            displayedMarkersNew[markerId]?.routeSelected = true
            var markerAId = markerId
            while let markerA = allMarkers[markerAId], let markerBId = markerA.prevMarkerId, markerBId != selectedMarkerId {
                displayedMarkersNew[markerBId]?.routeSelected = true
                markerAId = markerBId
            }
        }
        
        // update route priority
        for markerId in displayedMarkersNew.keys {
            let startMarkerId = markerId
            var markerAId = markerId
            while let markerA = displayedMarkersNew[markerAId], let markerBId = markerA.prevMarkerId, let markerB = displayedMarkersNew[markerBId], markerBId != startMarkerId {
                let updatedPriority = max(markerA.priority, markerB.priority)
                displayedMarkersNew[markerBId]?.priority = updatedPriority
                markerAId = markerBId
            }
        }
        
        // low priorities aussortieren
        func filterMarkers(markers: [KeyType: MarkerData<KeyType>], limit: Int) -> [KeyType: MarkerData<KeyType>] {
            var markersNew = markers
            var lowestPriority: Int = 0
            while markersNew.count > limit {
                // more route markers then marker_display_limit
                if markersNew.allSatisfy({ _, marker in marker.priority + 1 < lowestPriority }) {
                    markersNew = [:]
                    break
                }
                markersNew = markersNew.filter { _, marker in marker.priority > lowestPriority || marker.routeSelected }
                lowestPriority += 1
            }
            return markersNew
        }
        
        let displayedRoutesFiltered = filterMarkers(markers: displayedMarkersNew, limit: route_display_limit)
        let displayedMarkersFiltered = filterMarkers(markers: displayedMarkersNew, limit: marker_display_limit)
        
//        for marker in displayedRoutesFiltered.values {
//            print("\(marker.name) -> \(marker.prevMarkerId)")
//        }
        
        displayedMarkers = displayedMarkersFiltered
        displayedRoutes = displayedRoutesFiltered
    }
}

struct MapViewPreview: View {
    
    @State private var allMarkers: [String: MarkerData<String>] = [:]
    @State private var selectedMarkerId: String? = nil
    @State private var counter = 1000
    @State private var centerOn: [String] = []
    @State private var buttonState: Bool = false
    @State private var markersFinished = true
    @State private var markersFailed = true
    
    var body: some View {
        VStack {
            MapView(allMarkers: $allMarkers, selectedMarkerId: $selectedMarkerId, centerOn: $centerOn, buttonState: $buttonState, markersFinished: $markersFinished, markersFailed: $markersFailed)
            Button("increment") {counter += 1; selectedMarkerId = "\(counter)"}
            Button("deselect") {selectedMarkerId = nil}
            if let markerId = selectedMarkerId {
                Text("\(markerId)")
            }
            else {
                Text("none")
            }
            Button("remove half") {
                var indexToRemove = 0
                let filteredDictionary = allMarkers.filter { _ in
                    defer { indexToRemove += 1 }
                    return indexToRemove % 2 == 0
                }
                allMarkers = filteredDictionary
            }
        }
        .onAppear {
            allMarkers = createExampleMarkers()
            selectedMarkerId = "\(counter)"
        }
        .onChange(of: selectedMarkerId) {
            if let markerId = selectedMarkerId {
                counter = Int(markerId)!
            }
        }
    }
    
    func createExampleMarkers() -> [String: MarkerData<String>] {
        let startingCoordinate: CLLocationCoordinate2D
        let numberOfMarkers: Int
        let markers: [String: MarkerData<String>]
//        let colors: [Color] = [.red, .blue, .green, .orange, .purple, .pink]
        
        startingCoordinate = CLLocationCoordinate2D(latitude: 52.387297, longitude: 13.396175)
        numberOfMarkers = 2000
        
        markers = (0..<numberOfMarkers).reduce(into: [String: MarkerData]()) { result, index in
            let key = index + 10
            let marker = MarkerData<String>(
                id: "\(key)",
                name: "Marker \(key)",
                coordinate: CLLocationCoordinate2D(latitude: startingCoordinate.latitude + Double(index) * 0.0003, longitude: startingCoordinate.longitude),
                prevCoordinate: index % 10 == 0 ? nil : CLLocationCoordinate2D(latitude: startingCoordinate.latitude + Double(index + 1) * 0.0003, longitude: startingCoordinate.longitude),
                prevMarkerId: index % 10 == 0 ? nil : "\(key - 1)",
                priority: index % 10,
//                color: colors.randomElement() ?? .primary
                transport: "S"
            )
            result["\(key)"] = marker
        }
        return markers
    }
}

struct MapViewPreview2: View {
    
    @State private var allMarkers: [String: MarkerData<String>] = [
        "1": MarkerData(id: "1", name: "Marker1", coordinate: CLLocationCoordinate2D(latitude: 52.000000, longitude: 13.000000)),
        "2": MarkerData(id: "2", name: "Marker2", coordinate: CLLocationCoordinate2D(latitude: 52.100000, longitude: 13.300000)),
        "3": MarkerData(id: "3", name: "Marker3", coordinate: CLLocationCoordinate2D(latitude: 52.000000, longitude: 13.000000)),
        "4": MarkerData(id: "4", name: "Marker4", coordinate: CLLocationCoordinate2D(latitude: 52.800000, longitude: 13.300000))]
    @State private var selectedMarkerId: String? = nil
    @State private var counter = 1000
    @State private var centerOn: [String] = []
    @State private var buttonState: Bool = false
    @State private var markersFinished = true
    @State private var markersFailed = true
    
    var body: some View {
        VStack {
            MapView(allMarkers: $allMarkers, selectedMarkerId: $selectedMarkerId, centerOn: $centerOn, buttonState: $buttonState, markersFinished: $markersFinished, markersFailed: $markersFailed)
            Button(action: {
                buttonState.toggle()
                if buttonState {
                    centerOn = ["2", "1"]
                }
                else {
                    centerOn = ["3", "4"]
                }
            }) {
                Text("center")
            }
        }
    }
}

#Preview {
    MapViewPreview()
}
