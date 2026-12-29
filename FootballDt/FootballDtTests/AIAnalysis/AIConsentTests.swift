//
//  AIConsentTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("Đồng ý trước khi gửi dữ liệu cho Gemini")
struct AIConsentTests {
    
    private func isWaitingForConsent(_ coordinator: AIAnalysisCoordinator) -> Bool {
        if case .consentRequired = coordinator.state { return true }
        return false
    }
    
    @Test("Chưa đồng ý thì không gửi gì, đồng ý rồi mới gửi")
    func asksFirst() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service, consent: .inMemory(granted: false))
        
        await coordinator.analyzeMatch(Samples.match(1))
        #expect(isWaitingForConsent(coordinator))
        #expect(service.prompts.isEmpty)
        
        coordinator.grantConsent()
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { service.prompts.count == 1 }
        #expect(service.prompts.count == 1)
        coordinator.cancelAnalysis()
    }
    
    @Test("Chưa đồng ý và chưa có key thì hỏi đồng ý trước, không hỏi key")
    func consentComesBeforeKey() async {
        let coordinator = await AIAnalysisCoordinator.fake(hasKey: false, consent: .inMemory(granted: false))
        await coordinator.analyzeMatch(Samples.match(1))
        #expect(isWaitingForConsent(coordinator))
    }
    
    @Test("Rút lại thì dừng bài đang viết và lần sau hỏi lại")
    func revoke() async {
        let service = FakeAIService()
        let coordinator = await AIAnalysisCoordinator.fake(service: service)
        coordinator.startAnalysis(Samples.match(1))
        await waitUntil { service.prompts.count == 1 }
        
        coordinator.revokeConsent()
        #expect(!coordinator.hasConsent)
        guard case .idle = coordinator.state else {
            Issue.record("Bài phân tích chưa dừng")
            return
        }
        
        await coordinator.analyzeMatch(Samples.match(1))
        #expect(isWaitingForConsent(coordinator))
        #expect(service.prompts.count == 1)
    }
    
    @Test("Lựa chọn còn sau khi mở lại app, đồng ý bản cũ thì phải hỏi lại")
    func persistence() throws {
        let name = "AIConsentTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        
        #expect(!AIConsentStore(defaults: defaults).isGranted)
        AIConsentStore(defaults: defaults).grant()
        #expect(AIConsentStore(defaults: defaults).isGranted)
        
        defaults.set(AIConsentStore.currentVersion - 1, forKey: "ai_consent_version")
        #expect(!AIConsentStore(defaults: defaults).isGranted)
    }
}

@Suite("Ghi nguồn dữ liệu")
struct DataSourceTests {
    @Test("Đúng nguyên văn câu football-data.org yêu cầu")
    func attribution() {
        #expect(DataSourceView.attribution == "Football data provided by the Football-Data.org API")
    }
}
