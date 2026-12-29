//
//  MatchAIAnalysisTests.swift
//  FootballDtTests
//

import AIManageKit
import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("Bấm phân tích AI ở một trận")
struct MatchAIAnalysisTests {
    
    private func manager(
        hasKey: Bool = true
        , headToHead: @escaping (Int) async throws -> [Match]
    ) async -> MatchAIAnalysisManager {
        MatchAIAnalysisManager(
            aiCoordinator: await .fake(hasKey: hasKey)
            , fetchMatchesByHeadToHeadUseCase: FetchMatchesByHeadToHeadUseCase(
                repository: FakeMatchRepository(headToHead: headToHead)
            )
        )
    }
    
    @Test("Chưa có API key thì mở cấu hình, không tải gì")
    func missingKey() async {
        var calls = 0
        let manager = await manager(hasKey: false) { _ in calls += 1; return [] }
        manager.handleAnalysisRequest(for: Samples.match(1))
        await waitUntil { manager.showAIConfigSheet }
        
        #expect(manager.showAIConfigSheet)
        #expect(!manager.showAnalysisView)
        #expect(calls == 0)
    }
    
    @Test("Có key thì tải lịch sử đối đầu của đúng trận rồi mới mở bài")
    func loadsHeadToHead() async {
        let gate = Gate<Int, [Match]>()
        let manager = await manager { try await gate.wait(for: $0) }
        manager.handleAnalysisRequest(for: Samples.match(7))
        await waitUntil { gate.calls == [7] }
        
        #expect(manager.isLoadingEncounters)
        #expect(!manager.showAnalysisView)
        
        await gate.finish(7, with: .success([Samples.match(3)]))
        await waitUntil { manager.showAnalysisView }
        #expect(manager.showAnalysisView)
        #expect(!manager.isLoadingEncounters)
        #expect(manager.selectedMatchForAnalysis?.id == 7)
        #expect(manager.matchesByHeadToHead?.matches?.map(\.id) == [3])
    }
    
    @Test("Không tải được lịch sử đối đầu thì vẫn mở bài")
    func headToHeadFails() async {
        let manager = await manager { _ in throw FootballAPIError.unavailable }
        manager.handleAnalysisRequest(for: Samples.match(7))
        await waitUntil { manager.showAnalysisView }
        
        #expect(manager.showAnalysisView)
        #expect(!manager.isLoadingEncounters)
        #expect(manager.matchesByHeadToHead == nil)
    }
    
    @Test("Trận chưa xác định đội thì mở bài luôn, không gọi API")
    func unknownTeams() async {
        var calls = 0
        let manager = await manager { _ in calls += 1; return [] }
        manager.handleAnalysisRequest(for: Samples.match(7, awayTeamID: nil))
        await waitUntil { manager.showAnalysisView }
        
        #expect(manager.showAnalysisView)
        #expect(calls == 0)
    }
}

@MainActor
@Suite("Chạy bài phân tích AI")
struct AIAnalysisCoordinatorTests {
    
    private func completed(_ coordinator: AIAnalysisCoordinator) -> AnalysisResult? {
        guard case .completed(let result) = coordinator.state else { return nil }
        return result
    }
    
    @Test("Nhận từng đoạn, ghép thành bài và đọc ra dự đoán")
    func success() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service)
        let history = MatchesByHeadToHead(matches: [Samples.match(3, home: 4, away: 2)])
        
        coordinator.startAnalysis(Samples.match(1), matchesByHeadToHead: history)
        await waitUntil { service.prompts.count == 1 }
        #expect(service.prompts.first?.contains("| **Đội Nhà** | Arsenal FC |") == true)
        #expect(service.prompts.first?.contains("Arsenal FC 4 - 2 Chelsea FC") == true)
        
        service.stream(0).yield("**Tỷ số dự đoán:** 2-1\n")
        await waitUntil { !coordinator.streamedMarkdown.isEmpty }
        #expect(coordinator.streamedMarkdown == "**Tỷ số dự đoán:** 2-1\n")
        #expect(!coordinator.isStreamComplete)
        
        service.stream(0).yield("**Độ tin cậy:** Cao")
        service.stream(0).finish()
        await waitUntil { completed(coordinator) != nil }
        
        let result = completed(coordinator)
        #expect(coordinator.isStreamComplete)
        #expect(result?.markdown == "**Tỷ số dự đoán:** 2-1\n**Độ tin cậy:** Cao")
        #expect(result?.prediction?.outcome == .homeWin)
        #expect(result?.prediction?.predictedScore?.home == 2)
        #expect(result?.confidence == .high)
    }
    
    private func prompt(in language: AppLanguage) async throws -> String {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service, language: language)
        let side = AggregatesTeam(id: 57, name: "Arsenal FC", wins: 1, draws: 0, losses: 0)
        let history = MatchesByHeadToHead(
            aggregates: Aggregates(numberOfMatches: 1, totalGoals: 6, homeTeam: side, awayTeam: AggregatesTeam(id: 61, name: "Chelsea FC", wins: 0, draws: 0, losses: 1))
            , matches: [Samples.match(3, home: 4, away: 2)]
        )
        coordinator.startAnalysis(Samples.match(1), matchesByHeadToHead: history)
        await waitUntil { service.prompts.count == 1 }
        return try #require(service.prompts.first)
    }
    
    @Test("Prompt không xin gợi ý cá cược, và dặn AI không tự thêm", arguments: [
        (AppLanguage.vietnamese, "Không đưa ra gợi ý cá cược, kèo hay tỷ lệ cược.", "### 4. ⚠️ Rủi Ro")
        , (.english, "Do not give betting suggestions, tips or odds.", "### 4. ⚠️ Risks")
    ])
    func noBetting(language: AppLanguage, warning: String, lastSection: String) async throws {
        let prompt = try await prompt(in: language)
        #expect(prompt.contains(warning))
        #expect(prompt.contains(lastSection))
        
        let rest = prompt.replacingOccurrences(of: warning, with: "").lowercased()
        for word in ["cược", "kèo", "tài/xỉu", "handicap", "betting", "odds"] {
            #expect(!rest.contains(word))
        }
    }
    
    @Test("App tiếng Anh thì prompt chỉ có tiếng Anh, đủ dữ liệu của trận")
    func englishPrompt() async throws {
        let prompt = try await prompt(in: .english)
        #expect(prompt.contains("Please answer in English"))
        #expect(prompt.contains("| **Home Team** | Arsenal FC |"))
        #expect(prompt.contains("Arsenal FC 4 - 2 Chelsea FC"))
        #expect(prompt.contains("| Home Wins | 1 | 100.0% |"))
        #expect(prompt.contains("Home team has the upper hand"))
        // Chữ chỉ có trong tiếng Việt
        #expect(prompt.range(of: "[ăâđêôơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]", options: [.regularExpression, .caseInsensitive]) == nil)
    }
    
    @Test("Đọc được dự đoán và độ tin cậy từ bài tiếng Anh")
    func englishResult() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service, language: .english)
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { service.prompts.count == 1 }
        service.stream(0).yield("### 3. 🎲 Detailed Prediction\n- **Result:** Away win\n- **Predicted Score:** 1-2\n- **Confidence:** Low")
        service.stream(0).finish()
        await waitUntil { completed(coordinator) != nil }
        
        let result = completed(coordinator)
        #expect(result?.prediction?.outcome == .awayWin)
        #expect(result?.prediction?.predictedScore?.away == 2)
        #expect(result?.confidence == .low)
    }
    
    @Test("Đóng bài giữa chừng rồi mở trận khác: bài cũ không lẫn vào bài mới")
    func cancelThenRestart() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service)
        
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { service.prompts.count == 1 }
        service.stream(0).yield("cũ")
        await waitUntil { coordinator.streamedMarkdown == "cũ" }
        
        coordinator.cancelAnalysis()
        #expect(coordinator.streamedMarkdown.isEmpty)
        
        coordinator.startAnalysis(Samples.match(2))
        await waitUntil { service.prompts.count == 2 }
        service.stream(1).yield("mới")
        await waitUntil { coordinator.streamedMarkdown == "mới" }
        
        // Bài cũ chỉ tới khi bài mới đã hiện chữ
        service.stream(0).yield("cũ đến trễ")
        service.stream(0).finish()
        try? await Task.sleep(for: .milliseconds(300))
        #expect(coordinator.streamedMarkdown == "mới")
        #expect(completed(coordinator) == nil)
        
        service.stream(1).finish()
        await waitUntil { completed(coordinator) != nil }
        
        #expect(completed(coordinator)?.match.id == 2)
        #expect(completed(coordinator)?.markdown == "mới")
    }
    
    @Test("Gemini báo lỗi thì hiện lỗi")
    func serviceFails() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service)
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { service.prompts.count == 1 }
        service.stream(0).finish(throwing: AIError.rateLimitExceeded)
        
        func isRateLimited() -> Bool {
            guard case .error(.aiServiceError(.rateLimitExceeded)) = coordinator.state else { return false }
            return true
        }
        await waitUntil { isRateLimited() }
        #expect(isRateLimited())
    }
    
    @Test("Chưa có key thì yêu cầu cấu hình, không gọi Gemini")
    func missingKey() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service, hasKey: false)
        await coordinator.analyzeMatch(Samples.match(1))
        
        guard case .configurationRequired = coordinator.state else { Issue.record("\(coordinator.state)"); return }
        #expect(service.prompts.isEmpty)
    }
}
