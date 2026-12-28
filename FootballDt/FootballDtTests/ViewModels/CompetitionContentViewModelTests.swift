//
//  CompetitionContentViewModelTests.swift
//  FootballDtTests
//

import Foundation
import StateManagementKit
import Testing
@testable import FootballDt

/// Ba tab của một giải tải dữ liệu theo cùng một cách, nên dùng chung một bộ test
enum CompetitionTab: CaseIterable {
    case leaderboard, teams, scorers
}

@MainActor
@Suite("ViewModel xếp hạng, đội và ghi bàn")
struct CompetitionContentViewModelTests {
    
    /// Những gì màn hình sẽ hiện. `loaded` giữ mã giải của dữ liệu đang có.
    enum Screen: Equatable {
        case idle, loading, loaded(String?), failed(String)
    }
    
    struct Tab {
        let load: (String) async -> Void
        let reset: () -> Void
        let screen: () -> Screen
        let calls: () -> [String]
        /// Trả kết quả cho request của một giải, hoặc trả lỗi nếu có `error`
        let finish: (String, FootballAPIError?) async -> Void
    }
    
    private func screen<Content>(_ state: AsyncState<Content>, _ competition: (Content) -> Competition?) -> Screen {
        switch state {
        case .idle: .idle
        case .loading: .loading
        case .success(let content): .loaded(competition(content)?.code)
        case .failure(let error, _): .failed(error.localizedDescription)
        }
    }
    
    private func finish<Content>(_ gate: Gate<String, Content>, _ make: @escaping (Competition) -> Content) -> (String, FootballAPIError?) async -> Void {
        { code, error in
            await gate.finish(code, with: error.map { .failure($0) } ?? .success(make(Competition(id: 1, name: code, code: code))))
        }
    }
    
    private func tab(_ kind: CompetitionTab) -> Tab {
        switch kind {
        case .leaderboard:
            let gate = Gate<String, Leaderboard>()
            let model = LeaderboardViewModel(
                getLeaderboardUserCase: GetLeaderboardUserCase(repository: FakeLeaderboardRepository(gate: gate)))
            return Tab(
                load: { await model.load(competitionCode: $0) }
                , reset: { model.reset() }
                , screen: { screen(model.state) { $0.competition } }
                , calls: { gate.calls }
                , finish: finish(gate) { Leaderboard(competition: $0) })
        case .teams:
            let gate = Gate<String, CompetitionsTeams>()
            let model = CompetitionsTeamsViewModel(
                getCompetitionsTeamsUserCase: GetCompetitionsTeamsUserCase(repository: FakeCompetitionsTeamsRepository(gate: gate)))
            return Tab(
                load: { await model.load(competitionCode: $0) }
                , reset: { model.reset() }
                , screen: { screen(model.state) { $0.competition } }
                , calls: { gate.calls }
                , finish: finish(gate) { CompetitionsTeams(competition: $0) })
        case .scorers:
            let gate = Gate<String, CompetitionsScorers>()
            let model = CompetitionsScorersViewModel(
                getCompetitionsScorersUserCase: GetCompetitionsScorersUserCase(repository: FakeCompetitionsScorersRepository(gate: gate)))
            return Tab(
                load: { await model.load(competitionCode: $0) }
                , reset: { model.reset() }
                , screen: { screen(model.state) { $0.competition } }
                , calls: { gate.calls }
                , finish: finish(gate) { CompetitionsScorers(competition: $0) })
        }
    }
    
    @Test("Chưa tải, đang tải, rồi có dữ liệu", arguments: CompetitionTab.allCases)
    func success(_ kind: CompetitionTab) async {
        let tab = tab(kind)
        #expect(tab.screen() == .idle)
        
        let load = Task { await tab.load("PL") }
        await waitUntil { tab.calls() == ["PL"] }
        #expect(tab.screen() == .loading)
        
        await tab.finish("PL", nil)
        await load.value
        #expect(tab.screen() == .loaded("PL"))
    }
    
    @Test("Lỗi thì hiện đúng lời báo, Retry tải lại được", arguments: CompetitionTab.allCases)
    func retry(_ kind: CompetitionTab) async {
        let tab = tab(kind)
        let first = Task { await tab.load("PL") }
        await tab.finish("PL", .network("Offline"))
        await first.value
        #expect(tab.screen() == .failed("Offline"))
        
        let second = Task { await tab.load("PL") }
        await waitUntil { tab.calls().count == 2 }
        #expect(tab.screen() == .loading)
        await tab.finish("PL", nil)
        await second.value
        #expect(tab.screen() == .loaded("PL"))
    }
    
    @Test("Kết quả về trễ của giải cũ bị bỏ qua, dù thành công hay lỗi", arguments: CompetitionTab.allCases, [nil, FootballAPIError.unavailable])
    func staleResult(_ kind: CompetitionTab, _ oldError: FootballAPIError?) async {
        let tab = tab(kind)
        let old = Task { await tab.load("PL") }
        await waitUntil { tab.calls() == ["PL"] }
        let new = Task { await tab.load("CL") }
        
        await tab.finish("CL", nil)
        await new.value
        await tab.finish("PL", oldError)
        await old.value
        #expect(tab.screen() == .loaded("CL"))
    }
    
    @Test("Rời giải khi đang tải thì kết quả về sau không hiện", arguments: CompetitionTab.allCases, [nil, FootballAPIError.unavailable])
    func resetWhileLoading(_ kind: CompetitionTab, _ error: FootballAPIError?) async {
        let tab = tab(kind)
        let load = Task { await tab.load("PL") }
        await waitUntil { tab.calls() == ["PL"] }
        tab.reset()
        await tab.finish("PL", error)
        await load.value
        #expect(tab.screen() == .idle)
    }
    
    @Test("Tải giải khác thì không còn hiện dữ liệu giải cũ", arguments: CompetitionTab.allCases)
    func loadingHidesOldData(_ kind: CompetitionTab) async {
        let tab = tab(kind)
        let first = Task { await tab.load("PL") }
        await tab.finish("PL", nil)
        await first.value
        
        let second = Task { await tab.load("CL") }
        await waitUntil { tab.calls().count == 2 }
        #expect(tab.screen() == .loading)
        await tab.finish("CL", nil)
        await second.value
        #expect(tab.screen() == .loaded("CL"))
    }
    
    @Test("Ghi bàn xin tối đa 300 cầu thủ")
    func scorersLimit() async {
        let gate = Gate<String, CompetitionsScorers>()
        var limit: Int?
        let model = CompetitionsScorersViewModel(
            getCompetitionsScorersUserCase: GetCompetitionsScorersUserCase(
                repository: FakeCompetitionsScorersRepository(gate: gate) { limit = $0?.limit }))
        let load = Task { await model.load(competitionCode: "PL") }
        await gate.finish("PL", with: .success(CompetitionsScorers()))
        await load.value
        #expect(limit == 300)
    }
}
