//
//  Fakes.swift
//  FootballDtTests
//

import Foundation
@testable import FootballDt

struct FakeCompetitionRepository: CompetitionRepository {
    var result: () throws -> [Competition]
    
    func getAllCompetition() async throws -> [Competition] { try result() }
}

struct FakeLeaderboardRepository: LeaderboardRepository {
    let gate: Gate<String, Leaderboard>
    
    func getLeaderboard(by competitionCode: String, and season: String?) async throws -> Leaderboard {
        try await gate.wait(for: competitionCode)
    }
}

struct FakeTeamRepository: TeamRepository {
    let gate: Gate<Int, Team>
    
    func getTeamDetail(by teamID: Int) async throws -> Team {
        try await gate.wait(for: teamID)
    }
}

struct FakeMatchRepository: MatchRepository {
    var byCompetition: (String) async throws -> [Match] = { _ in [] }
    var headToHead: (Int) async throws -> [Match] = { _ in [] }
    
    func fetchMatchesByCompetition(competitionId: String, season: String?, filters: Filters?) async throws -> MatchesByCompetition {
        MatchesByCompetition(matches: try await byCompetition(competitionId))
    }
    
    func fetchMatchesByTeam(teamId: Int, filters: Filters?) async throws -> MatchesByTeam {
        MatchesByTeam(matches: [])
    }
    
    func fetchMatchesByHeadToHead(matchId: Int, filters: Filters?) async throws -> MatchesByHeadToHead {
        MatchesByHeadToHead(matches: try await headToHead(matchId))
    }
}
