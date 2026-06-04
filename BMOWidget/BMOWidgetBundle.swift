//
//  BMOWidgetBundle.swift
//  BMOWidget
//
//  Created by soestep on 6/2/26.
//

import WidgetKit
import SwiftUI

@main
struct BMOWidgetBundle: WidgetBundle {
    var body: some Widget {
        BMOWidget()
        BMOWidgetControl()
        BMOWidgetLiveActivity()
    }
}
