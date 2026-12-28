//
//  DebugLog.swift
//  FootballDt
//

import Foundation

/// In log khi phát triển. Bản Release không in gì và cũng không tính chuỗi log.
func debugLog(_ message: @autoclosure () -> String) {
    #if DEBUG
    print(message())
    #endif
}
