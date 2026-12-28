//
//  FootballResponseCache.swift
//  FootballDt
//
//  Created by Macbook on 28/12/26.
//

import Foundation

/// Thời gian dùng lại một response, theo mức dữ liệu hay đổi
enum CacheLifetime: TimeInterval {
    /// Trận và tỷ số
    case matches = 120
    /// Xếp hạng và ghi bàn, chỉ đổi sau mỗi trận
    case standings = 300
    /// Danh sách giải, đội và đội hình
    case reference = 3600
}

/// Giữ response trong bộ nhớ để mở lại một giải hay đội vừa xem thì không gọi API lần nữa.
/// Chỉ lưu response thành công, nên Retry sau khi lỗi luôn gọi API.
///
/// `NSCache` an toàn khi dùng từ nhiều luồng và tự bỏ bớt khi máy thiếu bộ nhớ.
final class FootballResponseCache: @unchecked Sendable {
    static let shared = FootballResponseCache()
    
    private final class Entry {
        let value: Any
        let expiresAt: Date
        
        init(value: Any, expiresAt: Date) {
            self.value = value
            self.expiresAt = expiresAt
        }
    }
    
    private let storage = NSCache<NSString, Entry>()
    private let now: () -> Date
    
    init(countLimit: Int = 60, now: @escaping () -> Date = Date.init) {
        self.now = now
        storage.countLimit = countLimit
    }
    
    func value<Value>(for key: String) -> Value? {
        guard let entry = storage.object(forKey: key as NSString) else { return nil }
        guard entry.expiresAt > now() else {
            storage.removeObject(forKey: key as NSString)
            return nil
        }
        return entry.value as? Value
    }
    
    func store<Value>(_ value: Value, for key: String, lifetime: CacheLifetime) {
        let entry = Entry(value: value, expiresAt: now().addingTimeInterval(lifetime.rawValue))
        storage.setObject(entry, forKey: key as NSString)
    }
}
