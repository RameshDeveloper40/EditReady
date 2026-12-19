//
//  Item.swift
//  EditReady
//
//  Created by Gadagoju Ramesh on 19/12/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
