//
//  Item.swift
//  AIKanban
//
//  Created by Heiko Witte on 25.02.26.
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
