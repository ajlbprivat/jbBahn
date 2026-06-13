//
//  TimeSelectorView.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 24.02.24.
//

import SwiftUI


struct TransportItemButtonView: View {
    let text: String
    let color: Color
    @Binding var selected: Bool
    let updateTransports: () -> ()
    var body: some View {
        Button(action: { selected.toggle(); updateTransports() }) {
            Text(text.uppercased())
                .fontWeight(.bold)
                .strikethrough(!selected)
                .foregroundStyle(.white)
                .padding(5)
                .background(color.opacity(selected ? 1.0 : 0.5))
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .lineLimit(1)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct TransportSelectView: View {
    @State private var busSelected = true
    @State private var sbahnSelected = true
    @State private var regioSelected = true
    @State private var intercitySelected = true
    @State private var otherSelected = true
    @State private var textFieldText = ""
    @Binding var customTransports: [String]
    @State private var customTransportsSelected: [Bool] = []
    @Binding var selectedTransport: String
    
    var body: some View {
        VStack(alignment: .trailing) {
            HStack {
                TransportItemButtonView(text: "S-Bahn", color: .transportS, selected: $sbahnSelected, updateTransports: updateTransports)
                TransportItemButtonView(text: "Regio", color: .transportRegio, selected: $regioSelected, updateTransports: updateTransports)
            }
            HStack {
                TransportItemButtonView(text: "Bus", color: .transportBus, selected: $busSelected, updateTransports: updateTransports)
                TransportItemButtonView(text: "Intercity", color: .transportIntercity, selected: $intercitySelected, updateTransports: updateTransports)
            }
            ForEach(customTransports.indices.filter({ $0 % 3 == 2 }), id: \.self) { index in
                HStack {
                    TransportItemButtonView(text: customTransports[index - 2], color: .transportCustom, selected: $customTransportsSelected[index - 2], updateTransports: updateTransports)
                    TransportItemButtonView(text: customTransports[index - 1], color: .transportCustom, selected: $customTransportsSelected[index - 1], updateTransports: updateTransports)
                    TransportItemButtonView(text: customTransports[index], color: .transportCustom, selected: $customTransportsSelected[index], updateTransports: updateTransports)
                }
            }
            HStack {
                if customTransports.count % 3 == 2 {
                    TransportItemButtonView(text: customTransports[customTransports.count - 2], color: .transportCustom, selected: $customTransportsSelected[customTransports.count - 2], updateTransports: updateTransports)
                    TransportItemButtonView(text: customTransports[customTransports.count - 1] , color: .transportCustom, selected: $customTransportsSelected[customTransports.count - 1], updateTransports: updateTransports)
                }
                else if customTransports.count % 3 == 1 {
                    TransportItemButtonView(text: customTransports[customTransports.count - 1] , color: .transportCustom, selected: $customTransportsSelected[customTransports.count - 1], updateTransports: updateTransports)
                }
                TransportItemButtonView(text: "Other", color: .transportOther, selected: $otherSelected, updateTransports: updateTransports)
            }
            HStack {
                TextField("Add Transport", text: $textFieldText)
                    .multilineTextAlignment(.trailing)
                Button(action: {
                    if textFieldText != "" {
                        customTransports.append(textFieldText.lowercased())
                        customTransportsSelected.append(!otherSelected)
                        textFieldText = ""
                        updateTransports()
                    }
                }) {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(.selection)
                    }
                    .buttonStyle(PlainButtonStyle())
            }
        }
    }
    func updateTransports() {
        var selectedTransportArray: [String] = []
        
        if busSelected != otherSelected { selectedTransportArray.append("bus") }
        if sbahnSelected != otherSelected { selectedTransportArray.append("s") }
        if regioSelected != otherSelected { selectedTransportArray.append("re"); selectedTransportArray.append("rb") }
        if intercitySelected != otherSelected { selectedTransportArray.append("ic"); selectedTransportArray.append("ice") }
        for index in customTransports.indices {
            if customTransportsSelected[index] != otherSelected {
                selectedTransportArray.append(customTransports[index])
            }
        }
        
        if selectedTransportArray.isEmpty && otherSelected {
            selectedTransport = ""
        }
        else {
            var selectedTransportNew: String = ""
            selectedTransportNew = otherSelected ? "-" : "+"
            selectedTransportNew += selectedTransportArray.joined(separator: "&")
            
            selectedTransport = selectedTransportNew
        }
    }
}

func getTimeAt(hour: Int = 0, minute: Int = 0) -> Date {
    // Get the current date and time
    let currentDate = Date()
    
    // Create a Calendar instance
    let calendar = Calendar.current
    
    // Get the components of the current date
    var dateComponents = calendar.dateComponents([.year, .month, .day], from: currentDate)
    
    // Set the time components to 00:00
    dateComponents.hour = hour
    dateComponents.minute = minute
    dateComponents.second = 0
    
    // Create a new Date with the modified components
    return calendar.date(from: dateComponents) ?? Date()
}

func getMinutesFromDate(date: Date) -> Int? {
    let calendar = Calendar.current
    
    // Create a new date representing today at midnight
    guard let midnight = calendar.date(bySettingHour: 0, minute: 0, second: 0, of: date) else {
        return nil
    }
    
    // Calculate the difference in minutes
    if let difference = calendar.dateComponents([.minute], from: midnight, to: date).minute {
        return difference
    } else {
        return nil
    }
}

struct TimeSelectorView: View {
    @Binding var selectValue: Date
//    @Binding var endValue: Int?
    var body: some View {
        DatePicker("Date Picker", selection: $selectValue, displayedComponents: [.hourAndMinute])
            .datePickerStyle(CompactDatePickerStyle())
            .labelsHidden()
//            .opacity(endValue == nil ? 0.5 : 1.0)
    }
}

struct ListEntryView<SelectType: Equatable, EndType, Content: View>: View {
    let name: String
    @Binding var selectValue: SelectType
    @Binding var endValue: EndType?
    let convert: (SelectType) -> (EndType?)
    let rhsView: () -> Content
    var body: some View {
        LabeledContent() {
            rhsView()
        } label: {
            Text(name)
                .foregroundStyle(endValue == nil ? .gray : .green)
                .onTapGesture {
                    if endValue == nil {
                        endValue = convert(selectValue)
                    }
                    else {
                        endValue = nil
                    }
                }
                .onChange(of: selectValue) {
                    endValue = convert(selectValue)
                }
        }
    }
}

struct ParameterSelectorView: View {
    @Binding var isViewVisible: Bool
    @Binding var receivedDict: [String: RouteStop]
    @Binding var finishedDownload: Bool
    @Binding var failedDownload: Bool
    @Binding var currentUUID: String
    let start_station: String
    let stationNames: [String: String]
    @State private var start_time: Date = Date()
    @State private var max_nodes: Int? = 100
    @State private var max_trip_minutes: Int? = nil
    @State private var end_station: String? = nil
    @State private var transition_minutes: Int? = nil
    @State private var wait_minutes: Int? = nil
    @State private var train_types: String? = nil
    
    @State private var max_nodes_select: String = "100"
    @State private var max_trip_minutes_select: Date = getTimeAt(hour: 1)
    @State private var end_station_select: String = ""
    @State private var transition_minutes_select: Date = getTimeAt(minute: 1)
    @State private var wait_minutes_select: Date = getTimeAt(hour: 1)
    @State private var train_types_select: String = ""
    
    @State private var isSearchSheetPresented = false
    @State private var isSearching = false
    
    @State private var customTransports: [String] = []
    
    var body: some View {
        NavigationStack {
            VStack {
                
                List {
                    Section(header: Text("Start Time")) {
                        DatePicker("Select Date and Time", selection: $start_time, displayedComponents: [.date, .hourAndMinute])
                            .datePickerStyle(GraphicalDatePickerStyle())
                    }
                    Section(header: Text("Settings")) {
                        ListEntryView(name: "Max Nodes", selectValue: $max_nodes_select, endValue: $max_nodes, convert: { Int($0) }) {
                            TextField("Number", text: $max_nodes_select)
                                .multilineTextAlignment(.trailing)
                        }
                        ListEntryView(name: "Max Trip Time", selectValue: $max_trip_minutes_select, endValue: $max_trip_minutes, convert: getMinutesFromDate) {
                            TimeSelectorView(selectValue: $max_trip_minutes_select)
                        }
//                        Text("\(max_trip_minutes ?? -1)")
                        ListEntryView(name: "Transition Time", selectValue: $transition_minutes_select, endValue: $transition_minutes, convert: getMinutesFromDate) {
                            TimeSelectorView(selectValue: $transition_minutes_select)
                        }
                        ListEntryView(name: "Wait Time", selectValue: $wait_minutes_select, endValue: $wait_minutes, convert: getMinutesFromDate) {
                            TimeSelectorView(selectValue: $wait_minutes_select)
                        }
                        ListEntryView(name: "Transport", selectValue: $train_types_select, endValue: $train_types, convert: { $0 != "" ? $0 : nil }) {
                            TransportSelectView(customTransports: $customTransports, selectedTransport: $train_types_select)
                        }
                        ListEntryView(name: "End Station", selectValue: $end_station_select, endValue: $end_station, convert: { $0 != "" ? $0 : nil }) {
                            Button(action: { isSearchSheetPresented = true }) {
                                Text(end_station_select != "" ? stationNames[end_station_select] ?? "Unknown Station" : "Select Station")
                                    .foregroundStyle(.selection)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        isViewVisible = false  // dismiss
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Apply") {
                        customTransportsFinal = customTransports
                        isViewVisible = false  // dismiss
                        DispatchQueue.global().async {
                            getRoutesProgressively(receivedDict: $receivedDict, finishedDownload: $finishedDownload, failedDownload: $failedDownload, currentUUID: $currentUUID, start_station: start_station, start_time: start_time, max_nodes: max_nodes, max_trip_minutes: max_trip_minutes, end_station: end_station, transition_minutes: transition_minutes, wait_minutes: wait_minutes, train_types: train_types)
                        }
                    }
                }
            }
        }
        // Search Sheet
        .sheet(isPresented: $isSearchSheetPresented) {
            SearchView<String>(dict: stationNames, onClickedKey: { end_station_select = $0; isSearchSheetPresented = false }, isSearching: $isSearching, maxEntries: 20)
                .presentationDetents([.large])
                .onChange(of: isSearching) {
                    if !isSearching {
                        isSearchSheetPresented = false
                    }
                }
        }
    }
}

struct ParameterSelectorViewPreview: View {
    @State private var isSheetPresented = true
    @State private var routeStops: [String: RouteStop] = [:]
    @State private var finishedDownload = true
    @State private var failedDownload = false
    @State private var currentUUID = "baum"
    let stationNames = ["one": "Station 1", "two": "Station 2"]
    
    var body: some View {
        Button("Select Date and Time") {
            isSheetPresented.toggle()
        }
        .padding()
        .sheet(isPresented: $isSheetPresented) {
            ParameterSelectorView(isViewVisible: $isSheetPresented, receivedDict: $routeStops, finishedDownload: $finishedDownload, failedDownload: $failedDownload, currentUUID: $currentUUID, start_station: "Station", stationNames: stationNames)
                .presentationDetents([.large])
        }
    }
}

#Preview {
    ParameterSelectorViewPreview()
}
