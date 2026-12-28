//
//  CompetitionViewModelTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("ViewModel giải, xếp hạng và đội")
struct CompetitionViewModelTests {
    
    // MARK: - Danh sách giải
    
    private func listViewModel(_ result: @escaping () throws -> [Competition]) -> ListCompetitionViewModel {
        ListCompetitionViewModel(
            getAllCompetitionUserCase: GetAllCompetitionUserCase(repository: FakeCompetitionRepository(result: result))
        )
    }
    
    @Test("Chỉ hiện các giải app hỗ trợ")
    func supportedCompetitions() async {
        let model = listViewModel {
            [Samples.premierLeague, Competition(id: 1, name: "Other", code: "XX"), Competition(id: 2, name: "No code")]
        }
        await waitUntil { model.listCompetitionStatus.isSuccess }
        
        #expect(model.listCompetitionStatus.data?.map(\.code) == ["PL"])
        #expect(model.getListCompetition(by: "PL,CL").map(\.code) == ["PL"])
    }
    
    @Test("Tải lỗi rồi thử lại được")
    func retryAfterFailure() async {
        var isOnline = false
        let model = listViewModel {
            guard isOnline else { throw FootballAPIError.network("Offline") }
            return [Samples.premierLeague]
        }
        await waitUntil { model.listCompetitionStatus.error != nil }
        #expect(model.listCompetitionStatus.error == "Offline")
        
        isOnline = true
        await model.getAllCompetition()
        #expect(model.listCompetitionStatus.isSuccess)
    }
    
    // MARK: - Xếp hạng
    
    @Test("Bảng xếp hạng về trễ của giải cũ bị bỏ qua")
    func staleLeaderboard() async {
        let gate = Gate<String, Leaderboard>()
        let model = LeaderboardViewModel(
            getLeaderboardUserCase: GetLeaderboardUserCase(repository: FakeLeaderboardRepository(gate: gate))
        )
        
        let old = Task { await model.getLeaderboard(by: "PL", and: nil) }
        await waitUntil { gate.calls == ["PL"] }
        let new = Task { await model.getLeaderboard(by: "CL", and: nil) }
        
        await gate.finish("CL", with: .success(Leaderboard(competition: Samples.championsLeague)))
        await new.value
        await gate.finish("PL", with: .failure(FootballAPIError.unavailable))
        await old.value
        
        #expect(model.leaderboardStatus.data?.competition?.code == "CL")
    }
    
    // MARK: - Đội
    
    private func teamViewModel(_ gate: Gate<Int, Team>) -> TeamViewModel {
        TeamViewModel(getTeamDetailUserCase: GetTeamDetailUserCase(repository: FakeTeamRepository(gate: gate)))
    }
    
    @Test("Bấm hai đội liên tiếp thì hiện đội bấm sau")
    func lastTappedTeamWins() async {
        let gate = Gate<Int, Team>()
        let model = teamViewModel(gate)
        
        model.loadTeamDetail(for: Samples.team(57))
        await waitUntil { gate.calls == [57] }
        model.loadTeamDetail(for: Samples.team(61))
        await gate.finish(61, with: .success(Samples.team(61, founded: 1905)))
        await waitUntil { model.teamStatus.isSuccess }
        await gate.finish(57, with: .success(Samples.team(57, founded: 1886)))
        try? await Task.sleep(nanoseconds: 50_000_000)
        
        #expect(model.selectedTeam?.id == 61)
        #expect(model.teamStatus.data?.founded == 1905)
    }
    
    @Test("Tải đội lỗi vẫn giữ tên đội, Retry tải lại đúng đội")
    func retryTeam() async {
        let gate = Gate<Int, Team>()
        let model = teamViewModel(gate)
        
        model.loadTeamDetail(for: Samples.team(57))
        #expect(model.selectedTeam?.displayName == "Arsenal")
        #expect(model.teamStatus.isLoading)
        
        await gate.finish(57, with: .failure(FootballAPIError.network("Offline")))
        await waitUntil { model.teamStatus.error != nil }
        #expect(model.selectedTeam?.id == 57)
        
        model.retry()
        await gate.finish(57, with: .success(Samples.team(57, founded: 1886)))
        await waitUntil { model.teamStatus.isSuccess }
        #expect(gate.calls == [57, 57])
        #expect(model.teamStatus.data?.founded == 1886)
    }
    
    @Test("Đội không có id thì báo lỗi, không gọi API")
    func teamWithoutID() {
        let gate = Gate<Int, Team>()
        let model = teamViewModel(gate)
        model.loadTeamDetail(for: Samples.team(nil))
        
        #expect(model.teamStatus.error != nil)
        #expect(gate.calls.isEmpty)
    }
}
