//
//  FavoriteMatches.swift
//  FootballDt
//

import Foundation

/// Các trận yêu thích, lưu trên máy.
/// Mọi màn dùng chung một đối tượng, nên cùng một trận luôn hiện giống nhau.
@MainActor
final class FavoriteMatches: ObservableObject {
    private static let key = "favorite_match_ids"
    
    @Published private var ids: Set<Int>
    private let defaults: UserDefaults
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        ids = Set(defaults.array(forKey: Self.key) as? [Int] ?? [])
    }
    
    func contains(_ matchID: Int) -> Bool {
        ids.contains(matchID)
    }
    
    func toggle(_ matchID: Int) {
        if ids.remove(matchID) == nil {
            ids.insert(matchID)
        }
        defaults.set(ids.sorted(), forKey: Self.key)
    }
}
