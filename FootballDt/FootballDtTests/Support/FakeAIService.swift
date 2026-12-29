//
//  FakeAIService.swift
//  FootballDtTests
//

import AIManageKit
import Foundation
@testable import FootballDt

/// Thay cho Gemini. Test tự gửi từng đoạn của bài phân tích.
final class FakeAIService: AIServiceProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var streams: [(prompt: String, continuation: AsyncThrowingStream<String, Error>.Continuation)] = []
    
    var prompts: [String] { lock.withLock { streams.map(\.prompt) } }
    
    /// Luồng của lần phân tích thứ `index`
    func stream(_ index: Int) -> AsyncThrowingStream<String, Error>.Continuation {
        lock.withLock { streams[index].continuation }
    }
    
    func sendStreamingRequest(_ request: AIRequest, apiKey: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            lock.withLock { streams.append((request.prompt, continuation)) }
        }
    }
    
    func sendRequest(_ request: AIRequest, apiKey: String) async throws -> AIResponse { AIResponse(text: "") }
    func validateAPIKey(_ key: String) async throws -> Bool { true }
    func countTokens(_ prompt: String, apiKey: String) async throws -> Int { 0 }
}

extension AIAnalysisCoordinator {
    /// Coordinator dùng service giả. Key chỉ nằm trong bộ nhớ, không đụng tới Keychain.
    @MainActor
    static func fake(
        service: FakeAIService = FakeAIService()
        , hasKey: Bool = true
        , language: AppLanguage = .vietnamese
        , consent: AIConsentStore = .inMemory(granted: true)
    ) async -> AIAnalysisCoordinator {
        let key = hasKey ? String(repeating: "k", count: 30) : nil
        let manager = AIManager(storage: MockAIStorage(initialKey: key), service: service)
        if hasKey {
            await waitUntil { manager.keyStatus == .valid }
        }
        return AIAnalysisCoordinator(aiManager: manager, language: language, consent: consent)
    }
}

extension AIConsentStore {
    /// Không đụng tới UserDefaults thật
    static func inMemory(granted: Bool) -> AIConsentStore {
        let store = AIConsentStore(defaults: MemoryDefaults())
        if granted { store.grant() }
        return store
    }
}

private final class MemoryDefaults: UserDefaults {
    private var values: [String: Int] = [:]
    
    override func integer(forKey key: String) -> Int { values[key] ?? 0 }
    override func set(_ value: Int, forKey key: String) { values[key] = value }
    override func removeObject(forKey key: String) { values[key] = nil }
}
