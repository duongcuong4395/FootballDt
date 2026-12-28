//
//  FootballDtApp.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI
import SDWebImageSVGCoder
import SDWebImage
import Networking

@main
struct FootballDtApp: App {
    
    /// Unit test chạy bên trong app. Khi đó không dựng giao diện, để test không gọi API thật.
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    
    init() {
        SDImageCodersManager.shared.addCoder(SDImageSVGCoder.shared)
        
        #if !DEBUG
        // NetworkLogger mặc định in mọi request, bản Release thì tắt hẳn
        NetworkLogger.shared.isEnabled = false
        #endif
    }
    
    var body: some Scene {
        WindowGroup {
            if !Self.isRunningTests {
                FootballDtView()
            }
        }
    }
}
