//
//  FavoriteMatchesTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("Trận yêu thích")
struct FavoriteMatchesTests {
    
    /// Chỗ lưu riêng cho test, không đụng tới dữ liệu của app
    private func withDefaults(_ body: (UserDefaults) -> Void) throws {
        let name = "FavoriteMatchesTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        body(defaults)
    }
    
    @Test("Chỉ đổi đúng trận, bấm lại thì bỏ")
    func toggle() throws {
        try withDefaults { defaults in
            let favorites = FavoriteMatches(defaults: defaults)
            favorites.toggle(1)
            #expect(favorites.contains(1))
            #expect(!favorites.contains(2))
            
            favorites.toggle(1)
            #expect(!favorites.contains(1))
        }
    }
    
    @Test("Mở lại app thì trận đã chọn vẫn còn, trận đã bỏ thì không")
    func survivesRelaunch() throws {
        try withDefaults { defaults in
            let before = FavoriteMatches(defaults: defaults)
            before.toggle(1)
            before.toggle(2)
            before.toggle(1)
            
            let after = FavoriteMatches(defaults: defaults)
            #expect(!after.contains(1))
            #expect(after.contains(2))
        }
    }
}
