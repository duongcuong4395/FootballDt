//
//  MatchesViewModelTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("ViewModel danh sách trận")
struct MatchesViewModelTests {
    
    private func viewModel(_ matches: @escaping (String) async throws -> [Match]) -> MatchesByCompetitionViewModel {
        MatchesByCompetitionViewModel(
            fetchMatchesByCompetitionUseCase: FetchMatchesByCompetitionUseCase(
                repository: FakeMatchRepository(byCompetition: matches)
            )
        )
    }
    
    @Test("Tải xong thì trận xếp từ đầu mùa")
    func success() async {
        let model = viewModel { _ in
            [Samples.match(2, date: "2027-01-01T15:00:00Z"), Samples.match(1, date: "2026-08-21T19:00:00Z")]
        }
        await model.loadMatches(by: "2021", and: nil)
        
        #expect(model.state.data?.map(\.id) == [1, 2])
        #expect(model.selectedMatches.map(\.id) == [1, 2])
    }
    
    @Test("Kết quả về trễ của giải cũ không đè lên giải mới")
    func staleResult() async {
        let gate = Gate<String, [Match]>()
        let model = viewModel { try await gate.wait(for: $0) }
        
        let old = Task { await model.loadMatches(by: "old", and: nil) }
        await waitUntil { gate.calls == ["old"] }
        let new = Task { await model.loadMatches(by: "new", and: nil) }
        
        await gate.finish("new", with: .success([Samples.match(2)]))
        await new.value
        await gate.finish("old", with: .success([Samples.match(1)]))
        await old.value
        
        #expect(model.state.data?.map(\.id) == [2])
    }
    
    @Test("Quay lại khi đang tải thì kết quả về sau bị bỏ")
    func resetWhileLoading() async {
        let gate = Gate<String, [Match]>()
        let model = viewModel { try await gate.wait(for: $0) }
        
        let load = Task { await model.loadMatches(by: "PL", and: nil) }
        await waitUntil { gate.calls == ["PL"] }
        model.reset()
        await gate.finish("PL", with: .success([Samples.match(1)]))
        await load.value
        
        #expect(model.state.data == nil)
        #expect(model.matchesByCompetition.isEmpty)
    }
    
    @Test("Hết lượt gọi: báo lỗi ngay và chỉ gọi một lần")
    func rateLimit() async {
        var calls = 0
        let model = viewModel { _ in
            calls += 1
            throw FootballAPIError.server(code: 429, message: "Wait 30 seconds.")
        }
        await model.loadMatches(by: "PL", and: nil)
        
        #expect(calls == 1)
        guard case .failure(let error, _) = model.state else { Issue.record("Phải ở trạng thái lỗi"); return }
        #expect("\(error)".contains("Wait 30 seconds."))
    }
    
    @Test("Tab giải đang chọn không còn thì về tab đầu")
    func selectedCompetition() async {
        let model = viewModel { id in
            id == "two"
                ? [Samples.match(1), Samples.match(2, competition: Samples.championsLeague)]
                : [Samples.match(3)]
        }
        await model.loadMatches(by: "two", and: nil)
        model.selectedCompetitionIndex = 1
        #expect(model.selectedMatches.map(\.id) == [2])
        
        await model.loadMatches(by: "one", and: nil)
        #expect(model.selectedCompetitionIndex == 0)
        #expect(model.selectedMatches.map(\.id) == [3])
    }
    
    @Test("Like chỉ đổi đúng trận, bấm lại thì bỏ")
    func toggleLike() async {
        let model = viewModel { _ in [Samples.match(1), Samples.match(2)] }
        await model.loadMatches(by: "PL", and: nil)
        
        model.toggleLike(matchId: 1)
        #expect(model.mutatedModel(withId: 1)?.like == true)
        #expect(model.mutatedModel(withId: 2)?.like == false)
        
        model.toggleLike(matchId: 1)
        #expect(model.mutatedModel(withId: 1)?.like == false)
    }
}

@MainActor
@Suite("ViewModel đối đầu")
struct HeadToHeadViewModelTests {
    
    private func viewModel(gate: Gate<Int, Team>? = nil, matches: [Match] = []) -> MatchesByHeadToHeadViewModel {
        MatchesByHeadToHeadViewModel(
            fetchMatchesByHeadToHeadUC: FetchMatchesByHeadToHeadUseCase(
                repository: FakeMatchRepository(headToHead: { _ in matches })
            )
            , getTeamDetailUserCase: GetTeamDetailUserCase(repository: FakeTeamRepository(gate: gate ?? Gate()))
        )
    }
    
    @Test("Lịch sử đối đầu xếp trận mới nhất trước")
    func newestFirst() async {
        let model = viewModel(matches: [
            Samples.match(1, date: "2020-01-01T15:00:00Z"), Samples.match(2, date: "2025-01-01T15:00:00Z")
        ])
        await model.getMatchesByHeadToHead(by: 9, and: nil)
        #expect(model.state.data?.map(\.id) == [2, 1])
    }
    
    @Test("Tải đúng đội nhà và đội khách")
    func teams() async {
        let gate = Gate<Int, Team>()
        let model = viewModel(gate: gate)
        let load = Task { await model.loadTeams(for: Samples.match(1, homeTeamID: 57, awayTeamID: 61)) }
        await gate.finish(61, with: .success(Samples.team(61)))
        await gate.finish(57, with: .success(Samples.team(57)))
        await load.value
        
        #expect(model.teamsStatus.data?.home.id == 57)
        #expect(model.teamsStatus.data?.away.id == 61)
    }
    
    @Test("Trận chưa xác định đội thì báo lỗi, không gọi API")
    func unknownTeam() async {
        let gate = Gate<Int, Team>()
        let model = viewModel(gate: gate)
        await model.loadTeams(for: Samples.match(1, awayTeamID: nil))
        
        #expect(model.teamsStatus.error != nil)
        #expect(gate.calls.isEmpty)
    }
}
