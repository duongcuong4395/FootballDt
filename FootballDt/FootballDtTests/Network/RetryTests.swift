//
//  RetryTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Tự thử lại khi lỗi")
struct RetryTests {
    
    private func attempts(failingWith errors: [Error]) async -> (calls: Int, succeeded: Bool) {
        var calls = 0
        let result: Int? = try? await retryingTemporaryFailures(initialDelay: 0.001) {
            calls += 1
            if calls <= errors.count { throw errors[calls - 1] }
            return calls
        }
        return (calls, result != nil)
    }
    
    @Test("Lỗi tạm thời thì gọi lại tới khi được")
    func temporaryFailure() async {
        let result = await attempts(failingWith: [FootballAPIError.network("offline"), FootballAPIError.unavailable])
        #expect(result.calls == 3)
        #expect(result.succeeded)
    }
    
    @Test("Dừng sau 3 lần")
    func givesUp() async {
        let result = await attempts(failingWith: Array(repeating: FootballAPIError.unavailable, count: 5))
        #expect(result.calls == 3)
        #expect(!result.succeeded)
    }
    
    @Test("Hết lượt gọi hay dữ liệu sai thì không gọi lại")
    func permanentFailure() async {
        let errors: [Error] = [FootballAPIError.server(code: 429, message: nil), FootballAPIError.invalidData, CancellationError()]
        for error in errors {
            let result = await attempts(failingWith: [error])
            #expect(result.calls == 1, "\(error)")
        }
    }
}
