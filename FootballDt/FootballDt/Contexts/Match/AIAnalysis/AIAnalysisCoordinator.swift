//
//  AIAnalysisCoordinator.swift
//  FootballDt
//
//  Created by Macbook on 13/1/26.
//

import Foundation
import Observation
import AIManageKit

/// Lưu model AI đã chọn để mọi màn và lần mở app sau dùng chung
enum AIModelStore {
    private static let key = "ai_selected_model"
    
    static func load() -> AIModelType? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(AIModelType.self, from: data)
    }
    
    static func save(_ model: AIModelType) {
        guard let data = try? JSONEncoder().encode(model) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

class AIAnalysisCoordinator: ObservableObject {
    
    // MARK: - Dependencies
    @Published private(set) var aiManager: AIManager
    
    // MARK: - State
    enum CoordinatorState {
        case idle
        /// Người dùng chưa đồng ý gửi dữ liệu cho Gemini
        case consentRequired
        case checkingConfiguration
        case configurationRequired(reason: String)
        case ready
        case preparingAnalysis
        case analyzing(progress: Double)
        case completed(result: AnalysisResult)
        case error(AIAnalysisError)
    }
    
    @Published private(set) var state: CoordinatorState = .idle
    @Published private(set) var streamedMarkdown: String = ""
    @Published private(set) var isStreamComplete: Bool = false
    
    /// Phiên phân tích đang chạy, giữ lại để hủy được
    private var analysisTask: Task<Void, Never>?
    
    /// Ngôn ngữ của bài phân tích
    private let language: AppLanguage
    
    private let consent: AIConsentStore
    
    // MARK: - Initialization
    init(aiManager: AIManager, language: AppLanguage = .current, consent: AIConsentStore = AIConsentStore()) {
        self.aiManager = aiManager
        self.language = language
        self.consent = consent
    }
    
    convenience init() {
        let manager = AIManager(
            useKeychain: true,
            configuration: AIConfiguration(
                model: AIModelStore.load() ?? .gemini25FlashLite,
                temperature: 0.7,
                maxOutputTokens: 4096,
                timeout: 60,
                retryAttempts: 3
            )
        )
        self.init(aiManager: manager)
    }
    
    // MARK: - Consent
    
    var hasConsent: Bool { consent.isGranted }
    
    @MainActor
    func grantConsent() {
        objectWillChange.send()
        consent.grant()
    }
    
    /// Rút lại đồng ý và dừng bài đang viết, nếu có
    @MainActor
    func revokeConsent() {
        objectWillChange.send()
        consent.revoke()
        cancelAnalysis()
    }
    
    // MARK: - Session Control
    
    /// Bắt đầu phiên phân tích mới, hủy phiên cũ nếu còn chạy
    @MainActor
    func startAnalysis(_ match: Match, matchesByHeadToHead: MatchesByHeadToHead? = nil) {
        cancelAnalysis()
        analysisTask = Task { [weak self] in
            await self?.analyzeMatch(match, matchesByHeadToHead: matchesByHeadToHead)
        }
    }
    
    /// Hủy phiên đang chạy, dừng luôn request Gemini, và đưa state về ban đầu.
    @MainActor
    func cancelAnalysis() {
        analysisTask?.cancel()
        analysisTask = nil
        reset()
    }
    
    // MARK: - Main Analysis Flow
    
    /// Match analysis with full validation
    func analyzeMatch(
        _ match: Match,
        matchesByHeadToHead: MatchesByHeadToHead? = nil
    ) async {
        // Phải đứng trước mọi bước khác, vì kiểm tra cấu hình cũng có thể gọi Gemini
        guard hasConsent else {
            await setState(.consentRequired)
            return
        }
        
        // Step 1: Check Configuration
        guard await validateConfiguration() else {
            return
        }
        
        // Step 2: Prepare Analysis
        await prepareAnalysis()
        guard !Task.isCancelled else { return }
        
        // Step 3: Execute Analysis với Streaming
        await executeStreamingAnalysis(match: match, matchesByHeadToHead: matchesByHeadToHead)
    }
    
    // MARK: - Configuration Validation
    
    /// Check the full AI configuration.
    private func validateConfiguration() async -> Bool {
        await setState(.checkingConfiguration)
        
        // Check 1: API Key exists
        guard await aiManager.hasValidKey() else {
            await setState(.configurationRequired(reason: String(localized: "The API Key has not been configured. Please add the Gemini API Key.")))
            return false
        }
        
        // Check 2: Validate API Key
        do {
            let key = try await aiManager.getAPIKey()
            
            // Check if the key is in a valid format
            if key.isEmpty || key.count < 20 {
                await setState(.configurationRequired(reason: String(localized: "The API key is invalid. Please check it again.")))
                return false
            }
            
            // Check 3: Key status
            if case .invalid = aiManager.keyStatus {
                await setState(.configurationRequired(reason: String(localized: "The API key is invalid or has expired.")))
                return false
            }
            
            // Check 4: Test connection (optional but recommended)
            if case .notConfigured = aiManager.keyStatus {
                // Try to validate by making a test request
                let testPrompt = "Hello"
                _ = try await aiManager.sendRequest(
                    prompt: testPrompt,
                    configuration: AIConfiguration(
                        maxOutputTokens: 10,
                        timeout: 10,
                        retryAttempts: 1
                    )
                )
            }
            
            await setState(.ready)
            return true
            
        } catch {
            await setState(.configurationRequired(reason: error.aiMessage))
            return false
        }
    }
    
    /// Can a quick check be performed to analyze it?
    func canAnalyze() async -> Bool {
        return await aiManager.hasValidKey() && aiManager.keyStatus == .valid
    }
    
    // MARK: - Prepare Analysis
    
    private func prepareAnalysis() async {
        await setState(.preparingAnalysis)
        
        // Reset state
        await MainActor.run {
            guard !Task.isCancelled else { return }
            self.streamedMarkdown = ""
            self.isStreamComplete = false
        }
        
        // Small delay for UI feedback
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
    }
    
    // MARK: - Execute Streaming Analysis
    
    private func executeStreamingAnalysis(
        match: Match,
        matchesByHeadToHead: MatchesByHeadToHead?
    ) async {
        do {
            await setState(.analyzing(progress: 0.0))
            
            // Build prompt
            let prompt = buildComprehensivePrompt(
                match: match,
                matchesByHeadToHead: matchesByHeadToHead
            )
            
            // Execute streaming request
            let stream = try await aiManager.sendStreamingRequest(
                prompt: prompt,
                configuration: AIConfiguration(
                    model: AIModelStore.load() ?? aiManager.configuration.model,
                    temperature: 0.7,
                    maxOutputTokens: 4096,
                    timeout: 90,
                    retryAttempts: 3
                )
            )
            
            var totalChunks = 0
            var markdown = ""
            
            for try await chunk in stream {
                totalChunks += 1
                markdown += chunk
                
                await MainActor.run { [markdown] in
                    guard !Task.isCancelled else { return }
                    self.streamedMarkdown = markdown
                }
                
                // Update progress (estimate based on chunks)
                let progress = min(Double(totalChunks) / 100.0, 0.95)
                await setState(.analyzing(progress: progress))
            }
            
            // Khi task bị hủy, vòng lặp trên kết thúc bình thường nên phải kiểm tra lại
            guard !Task.isCancelled else { return }
            
            // Complete
            await MainActor.run {
                guard !Task.isCancelled else { return }
                self.isStreamComplete = true
            }
            
            let result = AnalysisResult(
                match: match,
                markdown: markdown,
                analyzedAt: Date(),
                prediction: extractPrediction(from: markdown, match: match),
                confidence: extractConfidence(from: markdown)
            )
            
            await setState(.completed(result: result))
            
        } catch let error as AIError {
            await setState(.error(.aiServiceError(error)))
        } catch {
            await setState(.error(.unknown(error.localizedDescription)))
        }
    }
    
    // MARK: - Prompt Builder
    
    private func buildComprehensivePrompt(
        match: Match,
        matchesByHeadToHead: MatchesByHeadToHead?
    ) -> String {
        var sections: [String] = []
        
        func text(_ content: (vn: String, en: String)) -> String {
            language == .vietnamese ? content.vn : content.en
        }
        
        let intro: (vn: String, en: String) = ("""
                # ⚽ Phân Tích Trận Đấu Bóng Đá
                
                Bạn là chuyên gia phân tích bóng đá. Hãy phân tích chi tiết trận đấu sau và đưa ra dự đoán chính xác.
                """
        , """
        # ⚽ Football Match Analysis

        You are a football analysis expert. Analyze the following match in detail and make an accurate prediction.
        """
        )
        
        let matchInformation: (vn: String, en: String) = ( """
                    
                    ## 📋 Thông Tin Trận Đấu
                    
                    | Thông Tin | Chi Tiết |
                    |-----------|----------|
                    | **Đội Nhà** | \(match.homeTeam.name ?? "Unknown") |
                    | **Đội Khách** | \(match.awayTeam.name ?? "Unknown") |
                    | **Giải Đấu** | \(match.competition.name) |
                    | **Quốc Gia** | \(match.area.name ?? "Unknown") |
                    | **Thời Gian** | \(match.eventTime) |
                    | **Vòng Đấu** | \(match.matchday.map { "Vòng \($0)" } ?? "N/A") |
                    | **Giai Đoạn** | \(match.stage ?? "Regular") |
            """
            , """
        
        ## 📋 Match Information

        | Information | Details |
        |-----------|----------|
        | **Home Team** | \(match.homeTeam.name ?? "Unknown") |
        | **Away Team** | \(match.awayTeam.name ?? "Unknown") |
        | **Tournament** | \(match.competition.name) |
        | **Country** | \(match.area.name ?? "Unknown") |
        | **Time** | \(match.eventTime) |
        | **Round** | \(match.matchday.map { "Round \($0)" } ?? "N/A") |
        | **Stage** | \(match.stage ?? "Regular") |
        """
        )
        
        // Header
        sections.append(text(intro))
        
        // Match Info
        sections.append(text(matchInformation))
        
        
        
        // Previous Encounters
        if let encounters = matchesByHeadToHead,
           let matches = encounters.matches,
           !matches.isEmpty {
            
            let historyOfConfrontation: (vn: String, en: String) = ("""
                
                ## 📜 Lịch Sử Đối Đầu

                **\(min(matches.count, 10)) trận gần nhất:**
                """, """
            ## 📜 Head-to-Head History

            **Last \(min(matches.count, 10)) matches:**
            """
            )
            
            sections.append(text(historyOfConfrontation))
            
            var encountersList = ""
            for (index, prevMatch) in matches.prefix(10).enumerated() {
                let homeScore = prevMatch.score.fullTime.home ?? 0
                let awayScore = prevMatch.score.fullTime.away ?? 0
                let result = homeScore > awayScore ? "🏠" : (homeScore < awayScore ? "✈️" : "🤝")
                
                encountersList += """
                
                \(index + 1). **\(prevMatch.homeTeam.name ?? "") \(homeScore) - \(awayScore) \(prevMatch.awayTeam.name ?? "")** \(result)
                   - \(text((vn: "Ngày", en: "Date"))): \(prevMatch.eventTime)
                   - \(text((vn: "Giải", en: "Tournament"))): \(prevMatch.competition.name)
                """
            }
            sections.append(encountersList)
            
            // Aggregates
            if let agg = encounters.aggregates {
                let totalMatches = agg.numberOfMatches
                let homeWins = agg.homeTeam.wins
                let draws = agg.homeTeam.draws
                let awayWins = agg.awayTeam.wins
                
                let summaryStatistics: (vn: String, en: String) = ("""
                
                ### 📈 Thống Kê Tổng Hợp
                
                | Chỉ Số | Số Trận | Tỷ Lệ |
                |--------|---------|-------|
                | **Tổng số trận** | \(totalMatches) | 100% |
                | Đội nhà thắng | \(homeWins) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(homeWins)/Double(totalMatches)*100) : "0%") |
                | Hòa | \(draws) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(draws)/Double(totalMatches)*100) : "0%") |
                | Đội khách thắng | \(awayWins) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(awayWins)/Double(totalMatches)*100) : "0%") |
                
                **Xu hướng lịch sử:** \(homeWins > awayWins ? "Đội nhà chiếm ưu thế" : (awayWins > homeWins ? "Đội khách chiếm ưu thế" : "Cân bằng sức mạnh"))
                """, """
                
                ### 📈 Summary Statistics

                | Metric | Matches | Percentage |
                |--------|---------|-------|
                | **Total Matches** | \(totalMatches) | 100% |
                | Home Wins | \(homeWins) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(homeWins)/Double(totalMatches)*100) : "0%") |
                | Draws | \(draws) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(draws)/Double(totalMatches)*100) : "0%") |
                | Away Wins | \(awayWins) | \(totalMatches > 0 ? String(format: "%.1f%%", Double(awayWins)/Double(totalMatches)*100) : "0%") |

                **Historical Trend:** \(homeWins > awayWins ? "Home team has the upper hand" : (awayWins > homeWins ? "Away team has the upper hand" : "Evenly matched"))
                """)
                
                sections.append(text(summaryStatistics))
            }
        }
        
        let analysisRequest: (vn: String, en: String) = ("""
        
        ## 🎯 Yêu Cầu Phân Tích
        
        Hãy phân tích toàn diện và cung cấp:
        
        ### 1. 📊 Phân Tích Phong Độ
        - Đánh giá phong độ gần đây của cả hai đội
        - Phân tích điểm mạnh và điểm yếu
        - So sánh sức mạnh tấn công và phòng ngự
        
        ### 2. 🔍 Yếu Tố Quyết Định
        Liệt kê **5 yếu tố chính** ảnh hưởng đến kết quả:
        - Phong độ hiện tại
        - Lợi thế sân nhà/khách
        - Lịch sử đối đầu
        - Động lực thi đấu
        - Tình hình lực lượng
        
        ### 3. 🎲 Dự Đoán Chi Tiết
        
        #### Kết Quả Dự Đoán:
        - **Kết quả:** [Đội nhà thắng / Hòa / Đội khách thắng]
        - **Tỷ số dự đoán:** [X-Y, số bàn của đội nhà đứng trước, không ghi tên đội]
        - **Độ tin cậy:** [chỉ chọn một: Cao / Trung Bình / Thấp]
        
        #### Lý Do:
        [Giải thích chi tiết dựa trên các yếu tố phân tích]
        
        ### 4. ⚠️ Rủi Ro & Biến Số
        - Các yếu tố bất ngờ có thể xảy ra
        - Kịch bản thay thế
        
        ---
        
        **Lưu ý:**
        - Hãy trả lời bằng tiếng Việt, sử dụng markdown formatting đẹp mắt với emoji phù hợp.
        - Không đưa ra gợi ý cá cược, kèo hay tỷ lệ cược.
        """, """
        
        ## 🎯 Analysis Requirements

        Please conduct a comprehensive analysis and provide:

        ### 1. 📊 Form Analysis
        - Assess the recent form of both teams
        - Analyze strengths and weaknesses
        - Compare attacking and defensive capabilities

        ### 2. 🔍 Decisive Factors
        List **5 key factors** influencing the outcome:
        - Current form
        - Home/Away advantage
        - Head-to-head history
        - Motivation
        - Team strength

        ### 3. 🎲 Detailed Prediction
        #### Predicted Result:
        - **Result:** [Home win / Draw / Away win]
        - **Predicted Score:** [X-Y, home team's goals first, no team names]
        - **Confidence:** [choose only one: High / Medium / Low]

        #### Reason:
        [Detailed explanation based on the analyzed factors]

        ### 4. ⚠️ Risks & Variables
        - Potential Unexpected Events
        - Alternative Scenarios

        ---

        **Note:**
        - Please answer in English, using neat markdown formatting with appropriate emojis.
        - Do not give betting suggestions, tips or odds.
        """)
        
        // Analysis Request
        sections.append(text(analysisRequest))
        
        return sections.joined(separator: "\n")
    }
    
    // MARK: - Parsing Helpers
    
    private func extractPrediction(from markdown: String, match: Match) -> MatchPrediction? {
        MatchForecastParser(
            homeNames: [match.homeTeam.name, match.homeTeam.shortName].compactMap { $0 },
            awayNames: [match.awayTeam.name, match.awayTeam.shortName].compactMap { $0 }
        )
        .prediction(from: markdown)
    }
    
    private func extractConfidence(from markdown: String) -> ConfidenceLevel {
        // Cho phép markdown xen giữa, ví dụ "**Độ tin cậy:** Cao" hoặc "**Confidence:** High"
        let pattern = #"(?:tin\s*cậy|confidence(?:\s*level)?|reliability)[:\s*_\[]*(cao|trung\s*bình|thấp|high|medium|low)"#
        
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: markdown, range: NSRange(markdown.startIndex..., in: markdown)),
              let levelRange = Range(match.range(at: 1), in: markdown) else {
            return .medium
        }
        
        switch markdown[levelRange].lowercased() {
        case "cao", "high": return .high
        case "thấp", "low": return .low
        default: return .medium
        }
    }
    
    // MARK: - State Management
    
    private func setState(_ newState: CoordinatorState) async {
        await MainActor.run {
            // Phiên đã hủy không được ghi đè state của phiên mới
            guard !Task.isCancelled else { return }
            self.state = newState
        }
    }
    
    // MARK: - Reset
    
    func reset() {
        state = .idle
        streamedMarkdown = ""
        isStreamComplete = false
    }
    
    // MARK: - Configuration Management
    
    func updateAPIKey(_ key: String) async throws {
        try await aiManager.setAPIKey(key)
    }
    
    func switchModel(_ model: AIModelType) {
        aiManager.switchModel(model)
    }
    
    /// Mỗi màn có coordinator riêng, nên lấy lại model có thể đã được đổi ở màn khác
    func restoreSavedModel() {
        guard let saved = AIModelStore.load(),
              saved != aiManager.configuration.model else { return }
        switchModel(saved)
    }
}

// MARK: - Supporting Types

struct AnalysisResult {
    let match: Match
    let markdown: String
    let analyzedAt: Date
    let prediction: MatchPrediction?
    let confidence: ConfidenceLevel
}

struct MatchPrediction {
    let outcome: MatchOutcome
    let predictedScore: (home: Int, away: Int)?
}

enum MatchOutcome {
    case homeWin
    case draw
    case awayWin
    case uncertain
    
    var title: String {
        switch self {
        case .homeWin: String(localized: "Home win")
        case .draw: String(localized: "Draw")
        case .awayWin: String(localized: "Away win")
        case .uncertain: String(localized: "Uncertain")
        }
    }
    
    var emoji: String {
        switch self {
        case .homeWin: return "🏠"
        case .draw: return "🤝"
        case .awayWin: return "✈️"
        case .uncertain: return "❓"
        }
    }
    
    var color: String {
        switch self {
        case .homeWin: return "blue"
        case .draw: return "gray"
        case .awayWin: return "red"
        case .uncertain: return "orange"
        }
    }
}

enum ConfidenceLevel {
    case high
    case medium
    case low
    
    var title: String {
        switch self {
        case .high: String(localized: "High")
        case .medium: String(localized: "Medium")
        case .low: String(localized: "Low")
        }
    }
    
    var emoji: String {
        switch self {
        case .high: return "🎯"
        case .medium: return "🎲"
        case .low: return "❓"
        }
    }
}

enum AIAnalysisError: LocalizedError {
    case configurationRequired(String)
    case aiServiceError(AIError)
    case unknown(String)
    
    var errorDescription: String? {
        switch self {
        case .configurationRequired(let reason):
            return reason
        case .aiServiceError(let error):
            return error.aiMessage
        case .unknown(let message):
            return message
        }
    }
    
    /// Đổi key hoặc đổi model có thể hết lỗi
    var canFixInConfiguration: Bool {
        switch self {
        case .configurationRequired:
            return true
        case .aiServiceError(let error):
            switch error {
            case .invalidAPIKey, .keyNotFound, .rateLimitExceeded, .requestFailed: return true
            default: return false
            }
        case .unknown:
            return false
        }
    }
}
