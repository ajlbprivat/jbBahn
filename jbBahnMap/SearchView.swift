//
//  SearchView.swift
//  jbBahnMap
//
//  Created by Johannes Bade on 18.02.24.
//

import SwiftUI


struct SearchView<KeyType: Hashable>: View {
    let dict: [KeyType: String]
    let onClickedKey: (KeyType) -> ()
    @State private var searchText = ""
    @Binding var isSearching: Bool
    var maxEntries: Int = 10
    
    var body: some View {
        NavigationStack {
            SearchListView<KeyType>(searchText: $searchText, dict: dict, onClickedKey: onClickedKey, isSearching: $isSearching, maxEntries: maxEntries)
                .searchable(text: $searchText)
        }
    }
}

struct SearchListView<KeyType: Hashable>: View {
    @Binding var searchText: String
    let dict: [KeyType: String]
    let onClickedKey: (KeyType) -> ()
    @Binding var isSearching: Bool
    
    var maxEntries: Int
    var matchedStyle: [NSAttributedString.Key: Any] = [
        .font: UIFont.boldSystemFont(ofSize: 17),
    ]
    
    var values: [String] {Array(dict.values)}
    var keys: [KeyType] {Array(dict.keys)}
    var maxValueLen: Int {
        var maxLength = 0
        
        for value in values {
            let length = value.count
            maxLength = max(maxLength, length)
        }
        
        return maxLength}
    
    @State private var filteredEntries: [(KeyType, NSMutableAttributedString)] = []
    
    @Environment(\.isSearching) private var isSearchingEnv  // because of this the extra ListView is necessary
    @Environment(\.dismissSearch) private var dismissSearchEnv

    var body: some View {
            List(filteredEntries, id: \.0) { (key, text) in
                Button (action: {onClickedKey(key)}) {
                    Text(AttributedString(text))
                }
            }
            .listStyle(.plain)
            .onChange(of: searchText) {
                DispatchQueue.global().async { filterContentForSearchText() }
            }
            .onChange(of: isSearchingEnv) {
                isSearching = isSearchingEnv
            }
            .onChange(of: isSearching) {
                if isSearching == false {
                    dismissSearchEnv()
                }
            }
    }

    func filterContentForSearchText() {
        let searchTextLower = searchText.lowercased()
        let searchTextLen = searchTextLower.count
        if searchTextLen <= 0 {
            filteredEntries = []
            return
        }
        var filteredEntriesNew: [(KeyType, NSMutableAttributedString)] = []
        var i = 0
        while i + searchTextLen <= maxValueLen {
            for (key, value) in dict {
                if i + searchTextLen > value.count {
                    continue
                }
                let startIndex = value.index(value.startIndex, offsetBy: i)
                let endIndex = value.index(startIndex, offsetBy: searchTextLen)

                let substringToCheck = value[startIndex..<endIndex]
                if substringToCheck.lowercased() == searchTextLower {
                    let attributedString = NSMutableAttributedString(string: value)
                    attributedString.addAttributes(matchedStyle, range: NSRange(startIndex..<endIndex, in: value))
                    filteredEntriesNew.append((key, attributedString))
                    updateResults()
                    if filteredEntriesNew.count >= maxEntries {
                        return
                    }
                }
            }
            i += 1
        }
        updateResults()
        return
        
        func updateResults() {
            if searchTextLower == searchText.lowercased() {  // wenn nicht aktuell
                filteredEntriesNew.sort { $0.1.string.count < $1.1.string.count }
                filteredEntries = filteredEntriesNew
            }
        }
    }
}

struct SearchViewPreview: View {
var searchArray: [String] = ["hello", "you"]
    let booksDictionary: [String: String] = [
        "one": "Angels & Demons",
        "two": "Old Man's War",
        "three": "The Lock Artist",
        "four": "HTML5",
        "five": "Right Ho Jeeves",
        "six": "The Code of the Wooster",
        "seven": "Thank You Jeeves",
        "eight": "The DaVinci Code",
        "nine": "The Silmarillion",
        "ten": "Syrup",
        "eleven": "The Lost Symbol",
        "twelve": "The Book of Lies",
        "thirteen": "Lamb",
        "fourteen": "Fool",
        "fifteen": "Incompetence",
        "sixteen": "Fat",
        "seventeen": "Colony",
        "eighteen": "Backwards, Red Dwarf",
        "nineteen": "The Grand Design",
        "twenty": "The Book of Samson",
        "twenty-one": "The Preservationist",
        "twenty-two": "Fallen",
        "twenty-three": "Monster 1959"
    ]
    @State var isSearching = true
    var expandedBooksDictionary: [String: String] = [:]
    init() {
        for (key, value) in booksDictionary {
            for index in 1...10000 {
                let newKey = "\(key) \(index)"
                let newValue = "\(value) \(index)"
                expandedBooksDictionary[newKey] = newValue
            }
        }
    }
    var body: some View {
        SearchView(dict: expandedBooksDictionary, onClickedKey: { key in print(key) }, isSearching: $isSearching)
    }
}

#Preview {
    SearchViewPreview()
}
