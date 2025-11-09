//
//  Apple_watchApp.swift
//  Apple-watch
//
//  Created by kent.sun on 2025/11/9.
//

import SwiftUI

@main
struct Apple_watchApp: App {
    @StateObject private var connectivityManager = WatchConnectivityManager.shared

    var body: some Scene {
        WindowGroup {
            iOSContentView()
                .environmentObject(connectivityManager)
        }
    }
}
