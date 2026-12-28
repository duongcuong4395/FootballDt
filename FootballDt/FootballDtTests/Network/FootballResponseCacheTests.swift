//
//  FootballResponseCacheTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Cache response")
struct FootballResponseCacheTests {
    
    private final class Clock {
        var now = Date(timeIntervalSince1970: 0)
    }
    
    @Test("Dùng lại trong hạn, bỏ khi hết hạn", arguments: [CacheLifetime.matches, .standings, .reference])
    func expiry(lifetime: CacheLifetime) {
        let clock = Clock()
        let cache = FootballResponseCache(now: { clock.now })
        cache.store("data", for: "key", lifetime: lifetime)
        
        clock.now += lifetime.rawValue - 1
        #expect(cache.value(for: "key") == "data")
        
        clock.now += 1
        #expect(cache.value(for: "key") as String? == nil)
    }
    
    @Test("Không trả nhầm key hay nhầm kiểu dữ liệu")
    func wrongKeyOrType() {
        let cache = FootballResponseCache()
        cache.store("data", for: "key", lifetime: .matches)
        
        #expect(cache.value(for: "other") as String? == nil)
        #expect(cache.value(for: "key") as Int? == nil)
    }
}
