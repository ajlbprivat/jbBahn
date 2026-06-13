//
//  MainView.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 18.02.24.
//

import SwiftUI
import CoreLocation


let detentBottomSearch = PresentationDetent.height(105)
let detentBottomStation = PresentationDetent.height(55)
let detentMiddleStation = PresentationDetent.fraction(0.4)


var customTransportsFinal: [String] = []

func getTransportColor(_ mustSatisfy: (String) -> Bool) -> Color {
    if mustSatisfy("s") {
        return Color.transportS
    }
    else if mustSatisfy("bus") {
        return Color.transportBus
    }
    else if mustSatisfy("re") || mustSatisfy("rb") {
        return Color.transportRegio
    }
    else if mustSatisfy("ice") || mustSatisfy("ic") {
        return Color.transportIntercity
    }
    else if customTransportsFinal.contains(where: { mustSatisfy($0) }) {
        return Color.transportCustom
    }
    else {
        return Color.transportOther
    }
}

//func getTransportColorFromRoute(_ route: RouteStop) -> Color {
//    let train_type = route.train_type.lowercased()
//    var color = getTransportColor { train_type == $0 }
//    // if transport type is in line (e.g. train_type = VIA, line = RE23)
//    if color == Color.transportOther {
//        let line = route.line.lowercased()
//        color = getTransportColor { line.hasPrefix($0) }
//    }
//    return color
//}

func getTransportColor(_ train_type: String) -> Color {
    let train_type_lower = train_type.lowercased()
    return getTransportColor { train_type_lower == $0 }
}


struct MainView: View {
    @State private var stationInfo: [String: StationInfoStation] = [:]
    @State private var routeStops: [String: RouteStop] = [:]
    
    @State private var stationInfoMarkers: [String: MarkerData<String>] = [:]
    @State private var routeMarkers: [String: MarkerData<String>] = [:]
    @State private var mapMarkers: [String: MarkerData<String>] = [:]
    @State private var finishedDownload: Bool = true
    @State private var failedDownload: Bool = false
    @State private var currentUUID: String = ""
    
    @State private var selectedRoute: [RouteStop] = []
    
    @State private var isSearchSheetPresented = true
    @State private var isStationSheetPresented = false
    @State private var isTimeSelectorSheetPresented = false
    @State private var currentDetentSearch = detentBottomSearch
    @State private var currentDetentStation = detentMiddleStation
    @State private var selectedStation: String? = nil
    @State private var isSearching: Bool = false
    @State private var stationNames: [String: String] = [:]
    @State private var centerOn: [String] = []
    @State private var areRoutesDisplayed: Bool = false
    @State private var sheetUpdater = true
    
    var body: some View {
        MapView(allMarkers: $mapMarkers, selectedMarkerId: $selectedStation, centerOn: $centerOn, buttonState: $areRoutesDisplayed, markersFinished: $finishedDownload, markersFailed: $failedDownload, cameraCenterOffsetLatitude: 0.0015)
        // Search Sheet
            .sheet(isPresented: $isSearchSheetPresented) {
                SearchView<String>(dict: stationNames, onClickedKey: { selectedStation = $0 }, isSearching: $isSearching, maxEntries: 20)
                    .presentationDetents([.medium, .large, detentBottomSearch], selection: $currentDetentSearch)
                    .presentationBackgroundInteraction(.enabled)
                    .interactiveDismissDisabled() // Disable swipe-to-dismiss
                
                // Station Sheet
                    .sheet(isPresented: $isStationSheetPresented) {
                        VStack {
                            if let selectedStationUnwrapped = selectedStation {
                                let stationView = StationView(station: selectedStationUnwrapped, onDismiss: { selectedStation = nil }, onRoute: { isTimeSelectorSheetPresented = true }, onStationsLocate: { centerOn = $0.compactMap { stationInfo[$0]?.parent }; currentDetentStation = $0.count == 1 ? detentMiddleStation : detentBottomStation }, routeStops: selectedRoute, stationInfo: stationInfo)
                                if sheetUpdater {  // toolbar bugged fix (forces to reload on change)
                                    stationView
                                }
                                else {
                                    stationView
                                }
                            }
                            else {
                                Text("no station selected")
                            }
                        }
                        .presentationDetents([detentMiddleStation, .large, detentBottomStation], selection: $currentDetentStation)
                        .presentationBackgroundInteraction(.enabled)
                        .interactiveDismissDisabled() // Disable swipe-to-dismiss
                        // Time Selector Sheet
                        .sheet(isPresented: $isTimeSelectorSheetPresented) {
                            ParameterSelectorView(isViewVisible: $isTimeSelectorSheetPresented, receivedDict: $routeStops, finishedDownload: $finishedDownload, failedDownload: $failedDownload, currentUUID: $currentUUID, start_station: selectedStation ?? "No Station", stationNames: stationNames)
                                .presentationDetents([.large])
                        }
                    }
            }
            .onChange(of: isSearching) {
                if isSearching {
                    currentDetentSearch = PresentationDetent.large
                }
                else {
                    currentDetentSearch = detentBottomSearch
                }
            }
            .onAppear {
                DispatchQueue.global().async {
                    getStationInfo(receivedDict: $stationInfo, failedDownload: $failedDownload)
                }
            }
            .onChange(of: selectedStation) {
                if let selectedStationId = selectedStation {
                    
                    // update selected route
                    var selectedRouteNew: [RouteStop] = []
                    var routeAId = selectedStationId
                    while let routeA = routeStops[routeAId], let routeBId = stationInfo[routeA.station_d]?.parent, routeBId != selectedStationId {
                        selectedRouteNew.append(routeA)
                        routeAId = routeBId
                    }
                    
                    selectedRoute = selectedRouteNew.reversed()
                    isSearching = false
                    isStationSheetPresented = true
                    sheetUpdater.toggle()
                }
                else {
                    selectedRoute = []
                    currentDetentStation = detentMiddleStation
                    isStationSheetPresented = false
                }
            }
            .onChange(of: stationInfo) {
                var stationInfoMarkersNew: [String: MarkerData<String>] = [:]
                var stationNamesNew: [String: String] = [:]
                
                // Iterate through stationInfo entries
                for (stationId, station) in stationInfo {
                    guard station.parent == stationId else { continue }
                    if station.coords.count == 2, let latitude = Double(station.coords[0]), let longitude = Double(station.coords[1]) {
                        
                        // Create MarkerData and add to mapMarkers
                        let marker = MarkerData(
                            id: stationId,
                            name: station.name,
                            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
                            priority: station.meta.count
                        )
                        
                        stationInfoMarkersNew[stationId] = marker
                    }
                    stationNamesNew[stationId] = station.name  // for search
                }
                stationNames = stationNamesNew
                stationInfoMarkers = stationInfoMarkersNew
                if !areRoutesDisplayed {
                    mapMarkers = stationInfoMarkersNew
                }
            }
            .onChange(of: routeStops) {
                DispatchQueue.global().async {
                    var routeMarkersNew: [String: MarkerData<String>] = [:]
                    for (stationId, route) in routeStops {
                        guard let station = stationInfo[stationId], route.coords_a.count == 2 else { continue }
                        let prevCoordinate: CLLocationCoordinate2D?
                        if route.coords_d.count == 2 {
                            prevCoordinate = CLLocationCoordinate2D(latitude: route.coords_d[0], longitude: route.coords_d[1])
                        } else { prevCoordinate = nil }
                        
                        routeMarkersNew[stationId] = MarkerData(id: stationId,
                                                                name: station.name,
                                                                coordinate: CLLocationCoordinate2D(latitude: route.coords_a[0], longitude: route.coords_a[1]),
                                                                prevCoordinate: prevCoordinate,
                                                                prevMarkerId: stationInfo[route.station_d]?.parent,
                                                                priority: station.meta.count,
//                                                                color: getTransportColor(route.train_type)
                                                                transport: route.train_type
                        )
                    }
                    routeMarkers = routeMarkersNew
                    areRoutesDisplayed = true
                    mapMarkers = routeMarkersNew
//                    centerOn = Array(routeMarkersNew.keys)
                }
            }
            .onChange(of: areRoutesDisplayed) {
                if areRoutesDisplayed {
                    mapMarkers = routeMarkers
                }
                else {
                    mapMarkers = stationInfoMarkers
                }
            }
    }
}

struct MainViewPreview: View {
    var body: some View {
        MainView()
    }
}

#Preview {
    MainViewPreview()
}
