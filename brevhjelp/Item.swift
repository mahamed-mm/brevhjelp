//
//  Item.swift
//  brevhjelp
//
//  Created by Mahamed Mahad on 20/12/2026.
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
