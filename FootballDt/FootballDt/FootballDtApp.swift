//
//  FootballDtApp.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI
import SDWebImageSVGCoder
import SDWebImage

@main
struct FootballDtApp: App {
    
    /// Unit test chạy bên trong app. Khi đó không dựng giao diện, để test không gọi API thật.
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    
    init() {
        SDImageCodersManager.shared.addCoder(SDImageSVGCoder.shared)
    }
    
    var body: some Scene {
        WindowGroup {
            if !Self.isRunningTests {
                FootballDtView()
            }
            // GlassShapesDemo()
            // EnhancedDarkModeExamples()
        }
    }
}
