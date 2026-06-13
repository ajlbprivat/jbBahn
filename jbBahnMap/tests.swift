//
//  tests.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 28.01.24.
//

import SwiftUI
import MapKit

struct ContentViewTests: View {
    var body: some View {
        Map() {
            Marker("Marker Y", monogram: Text("LVhkkj"), coordinate: CLLocationCoordinate2D(latitude: 52.387297, longitude: 13.396175))
        }
    }
}


#Preview {
    ContentViewTests()
}
