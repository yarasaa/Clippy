//
//  ClippyApp.swift
//  Clippy
//
//  Created by Mehmet Akbaba on 17.09.2025.
//


import SwiftUI

@main
struct ClippyApp: App {
    #if DEBUG
    static let isTesting = ProcessInfo.processInfo.environment["CLIPPY_TESTS"] == "1"
        || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        || NSClassFromString("XCTestCase") != nil
    #endif

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var settings = SettingsManager.shared

    let persistenceController = PersistenceController.shared

    var body: some Scene {
        Settings {
            #if DEBUG
            if !Self.isTesting { settingsView }
            #else
            settingsView
            #endif
        }
    }

    private var settingsView: some View {
        SettingsView()
            .environment(\.managedObjectContext, persistenceController.container.viewContext)
            .environmentObject(settings)
    }
}
