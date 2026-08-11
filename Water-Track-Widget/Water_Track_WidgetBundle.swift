//
//  Water_Track_WidgetBundle.swift
//  Water-Track-Widget
//
//  Created by Pablo on 11.08.26.
//

import WidgetKit
import SwiftUI

@main
struct Water_Track_WidgetBundle: WidgetBundle {
    var body: some Widget {
        // Das Homescreen-Widget …
        Water_Track_Widget()
        // … und die Live Activity für den Sperrbildschirm.
        TrinkAktivitaetWidget()
    }
}
