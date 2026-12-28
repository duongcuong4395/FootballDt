//
//  Gate.swift
//  FootballDtTests
//

import Foundation

/// Giữ một lời gọi bất đồng bộ lại cho tới khi test cho nó trả kết quả.
/// Nhờ vậy test tự quyết định request nào về trước, không phụ thuộc thời gian chạy.
@MainActor
final class Gate<Key: Hashable, Value> {
    private var waiting: [Key: CheckedContinuation<Value, Error>] = [:]
    private(set) var calls: [Key] = []
    
    func wait(for key: Key) async throws -> Value {
        calls.append(key)
        return try await withCheckedThrowingContinuation { waiting[key] = $0 }
    }
    
    func finish(_ key: Key, with result: Result<Value, Error>) async {
        await waitUntil { self.waiting[key] != nil }
        waiting.removeValue(forKey: key)?.resume(with: result)
    }
}

/// Chờ điều kiện đúng, tối đa vài giây. Test sau đó tự kiểm tra kết quả.
@MainActor
func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) async {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition(), Date() < deadline {
        try? await Task.sleep(nanoseconds: 2_000_000)
    }
}
