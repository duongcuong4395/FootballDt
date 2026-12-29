//
//  GeminiRequestTests.swift
//  FootballDtTests
//

import AIManageKit
import Foundation
import Testing
@testable import FootballDt

/// Đi qua toàn bộ code thật từ coordinator tới `GeminiAIService`, chỉ thay máy chủ.
@MainActor
@Suite("Gọi Gemini: báo lỗi và hủy", .serialized)
struct GeminiRequestTests {
    
    private static let key = String(repeating: "k", count: 30)
    
    private func coordinator() async -> AIAnalysisCoordinator {
        let manager = AIManager(storage: MockAIStorage(initialKey: Self.key), service: GeminiAIService())
        await waitUntil { manager.keyStatus == .valid }
        return AIAnalysisCoordinator(aiManager: manager, consent: .inMemory(granted: true))
    }
    
    private func message(_ coordinator: AIAnalysisCoordinator) -> String? {
        guard case .error(let error) = coordinator.state else { return nil }
        return error.localizedDescription
    }
    
    struct Failure: Sendable, CustomTestStringConvertible {
        let name: String
        let reply: GeminiStub.Reply
        let expected: String
        var testDescription: String { name }
    }
    
    nonisolated static let failures: [Failure] = [
        .init(name: "key sai", reply: GeminiStub.error(400, "INVALID_ARGUMENT", "API key not valid.", reason: "API_KEY_INVALID"), expected: "API key is invalid"),
        .init(name: "hết hạn mức", reply: GeminiStub.error(429, "RESOURCE_EXHAUSTED", "You exceeded your current quota."), expected: "choose another model"),
        .init(name: "model không còn", reply: GeminiStub.error(404, "NOT_FOUND", "models/abc is not found."), expected: "models/abc is not found."),
        .init(name: "model quá tải", reply: GeminiStub.error(503, "UNAVAILABLE", "The model is overloaded."), expected: "The model is overloaded."),
        .init(name: "lỗi không phải JSON", reply: .init(status: 502, body: "<html>Bad gateway</html>"), expected: "502"),
        .init(name: "bị chặn nội dung", reply: .init(body: GeminiStub.events(#"{"promptFeedback":{"blockReason":"SAFETY"}}"#)), expected: "Content filtered"),
        .init(name: "bài bị cắt vì quá dài", reply: .init(body: GeminiStub.events(GeminiStub.chunk("Một nửa", finishReason: "MAX_TOKENS"))), expected: "output limit"),
    ]
    
    @Test("Người dùng thấy đúng lý do lỗi", arguments: failures)
    func showsReason(_ failure: Failure) async {
        GeminiStub.start(failure.reply)
        defer { GeminiStub.stop() }
        let coordinator = await coordinator()
        
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { message(coordinator) != nil }
        #expect(message(coordinator)?.contains(failure.expected) == true, "\(message(coordinator) ?? "không báo lỗi")")
        #expect(GeminiStub.requests.count == 1)
    }
    
    @Test("Lỗi do key hoặc model thì có nút mở cấu hình, lỗi mạng thì không")
    func offersConfiguration() {
        let fixable: [AIError] = [.invalidAPIKey, .rateLimitExceeded, .requestFailed("models/abc is not found.")]
        #expect(fixable.allSatisfy { AIAnalysisError.aiServiceError($0).canFixInConfiguration })
        #expect(!AIAnalysisError.aiServiceError(.networkError("offline")).canFixInConfiguration)
        #expect(!AIAnalysisError.aiServiceError(.timeout).canFixInConfiguration)
    }
    
    @Test("Đóng bài giữa chừng thì request dừng hẳn")
    func cancelStopsRequest() async {
        GeminiStub.start(.init(body: GeminiStub.events(GeminiStub.chunk("Đang viết")), finishes: false))
        defer { GeminiStub.stop() }
        let coordinator = await coordinator()
        
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { coordinator.streamedMarkdown == "Đang viết" }
        #expect(coordinator.streamedMarkdown == "Đang viết")
        #expect(GeminiStub.stopped == 0)
        
        coordinator.cancelAnalysis()
        await waitUntil { GeminiStub.stopped == 1 }
        #expect(GeminiStub.stopped == 1)
        #expect(coordinator.aiManager.lastError == nil)
        await waitUntil { !coordinator.aiManager.isLoading }
        #expect(!coordinator.aiManager.isLoading)
    }
    
    @Test("Đóng bài khi Gemini chưa trả chữ nào thì request cũng dừng")
    func cancelBeforeFirstChunk() async {
        GeminiStub.start(.init(finishes: false))
        defer { GeminiStub.stop() }
        let coordinator = await coordinator()
        
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { GeminiStub.requests.count == 1 }
        coordinator.cancelAnalysis()
        await waitUntil { GeminiStub.stopped == 1 }
        #expect(GeminiStub.stopped == 1)
    }
    
    @Test("Bài bình thường vẫn ghép đủ, key không nằm trong URL")
    func success() async throws {
        GeminiStub.start(.init(body: GeminiStub.events(
            GeminiStub.chunk("Tỷ số ")
            , GeminiStub.chunk("2-1", finishReason: "STOP")
        )))
        defer { GeminiStub.stop() }
        let coordinator = await coordinator()
        
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { coordinator.isStreamComplete }
        #expect(coordinator.streamedMarkdown == "Tỷ số 2-1")
        
        let request = try #require(GeminiStub.requests.first)
        #expect(request.value(forHTTPHeaderField: "x-goog-api-key") == Self.key)
        #expect(request.url?.absoluteString.contains(Self.key) == false)
    }
    
    @Test("Test Connection thành công dù câu trả lời bị cắt ở 10 token")
    func shortAnswer() async throws {
        GeminiStub.start(.init(body: GeminiStub.chunk("Hello! How can", finishReason: "MAX_TOKENS")))
        defer { GeminiStub.stop() }
        let response = try await coordinator().aiManager.sendRequest(prompt: "Hello, test connection")
        #expect(response.text == "Hello! How can")
        #expect(response.finishReason == .maxTokens)
    }
}
