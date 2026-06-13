//
//  jbBahnRequests.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 18.02.24.
//

import Foundation
import SwiftUI


struct StationInfoStation: Codable, Equatable {
    let name: String
    let meta: [String]
    let parent: String
    let coords: [String]
}

struct RouteStop: Codable, Equatable {
    let line: String
    let trip_id: String
    let train_number: String
    let time_a: String
    let train_type: String
    let station_a: String
    let platform_a: String
    let station_d: String
    let platform_d: String
    let stop_index_d: String
    let time_d: String
    let dest_station: String
    let coords_d: [Double]
    let coords_a: [Double]
}


private let urlBase: String = "http://jbpihome:8000/"
let session = URLSession.shared
let interval = 0.5 // seconds
let timeout = 2.0

// 3 funcs: getStationInfo, getRoutes, getRoutesProgressively

private func formattedDate(date: Date) -> String {
    let dateFormatter = DateFormatter()
    dateFormatter.dateFormat = "yyMMddHHmm"
    return dateFormatter.string(from: date)
}

private func getRoutesURL(urlBase: String, start_station: String, start_time: Date, max_nodes: Int?, max_trip_minutes: Int?, end_station: String?, transition_minutes: Int?, wait_minutes: Int?, train_types: String?) -> String {
    let start_station_string = start_station
    let start_time_string = formattedDate(date: start_time)
    let max_nodes_string = max_nodes != nil ? "\(max_nodes!)" : ""
    let max_trip_minutes_string = max_trip_minutes != nil ? "\(max_trip_minutes!)" : ""
    let end_station_string = end_station ?? ""
    let transition_minutes_string = transition_minutes != nil ? "\(transition_minutes!)" : ""
    let wait_minutes_string = wait_minutes != nil ? "\(wait_minutes!)" : ""
    let train_types_string = train_types != nil ? "\(train_types!)" : ""
    return "\(urlBase)/\(start_station_string)/\(start_time_string)/\(max_nodes_string)/\(max_trip_minutes_string)/\(end_station_string)/\(transition_minutes_string)/\(wait_minutes_string)/\(train_types_string)"
}

func getRoutesProgressively(receivedDict: Binding<[String: RouteStop]>, finishedDownload: Binding<Bool>, failedDownload: Binding<Bool>, currentUUID: Binding<String>, start_station: String, start_time: Date, max_nodes: Int? = nil, max_trip_minutes: Int? = nil, end_station: String? = nil, transition_minutes: Int? = nil, wait_minutes: Int? = nil, train_types: String? = nil) {
    finishedDownload.wrappedValue = false
    let myUUID = UUID().uuidString
    currentUUID.wrappedValue = myUUID
    let urlRoutesPart: String = "\(urlBase)\(myUUID)/part"
    let urlString = getRoutesURL(urlBase: urlRoutesPart, start_station: start_station, start_time: start_time, max_nodes: max_nodes, max_trip_minutes: max_trip_minutes, end_station: end_station, transition_minutes: transition_minutes, wait_minutes: wait_minutes, train_types: train_types)
    
    var receivedDictLocal: [String: RouteStop] = [:]
    
    if let url = URL(string: urlString) {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout // 10 seconds
        func fetchData() {
            guard currentUUID.wrappedValue == myUUID else { return }  // should not run in parallel with multiple requests
            let task = session.dataTask(with: request) { (data, response, error) in
                var failedDownloadLocal: Bool = true
                if let error = error {
                    print("Error: \(error)")
                    failedDownload.wrappedValue = true
                    return
                }
                
                if let httpResponse = response as? HTTPURLResponse {
                    // If status code is 206, wait for interval seconds and make the request again
                    if httpResponse.statusCode == 206 {
                        DispatchQueue.global().asyncAfter(deadline: .now() + interval) {
                            fetchData()
                        }
                    }
                    else {
                        finishedDownload.wrappedValue = true
                    }
                    
                    if let jsonData = data {
                        do {
                            let decoder = JSONDecoder()
                            let newDataDict = try decoder.decode([String: RouteStop].self, from: jsonData)
                            
                            // Merge the existing receivedDict with the new data if it exists, otherwise set it to the new data
                            receivedDictLocal.merge(newDataDict, uniquingKeysWith: { (_, new) in new })
                            receivedDict.wrappedValue = receivedDictLocal
                            failedDownloadLocal = false
                        } catch {
                            print("Error decoding JSON: \(error)")
                        }
                    }
                }
                failedDownload.wrappedValue = failedDownloadLocal
                if failedDownloadLocal {
                    // server would not send missed data
                }
            }
            task.resume()
        }
        // Start the initial data task
        fetchData()
    } else {
        print("Invalid URL")
        failedDownload.wrappedValue = true
    }
}

func getStationInfo(receivedDict: Binding<[String: StationInfoStation]>, failedDownload: Binding<Bool>) {
    var failedDownloadLocal: Bool = true
    let urlStationInfo: String = "\(urlBase)\(UUID().uuidString)/station_info"
    if let url = URL(string: urlStationInfo) {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout // 10 seconds
        let task = session.dataTask(with: request) { (data, response, error) in
            if let error = error {
                print("Error: \(error)")
                failedDownload.wrappedValue = true
                return
            }
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 200 {
                    if let jsonData = data {
                        do {
                            let decoder = JSONDecoder()
                            let newDataDict = try decoder.decode([String: StationInfoStation].self, from: jsonData)
                            receivedDict.wrappedValue = newDataDict
                            failedDownloadLocal = false
                        } catch {
                            print("Error decoding JSON: \(error)")
                        }
                    }
                }
                else {
                    print("Error unknown status code \(httpResponse.statusCode)")
                }
            }
            failedDownload.wrappedValue = failedDownloadLocal
        }
        task.resume()
    } else {
        print("Invalid URL for station_info")
        failedDownload.wrappedValue = true
    }
}
