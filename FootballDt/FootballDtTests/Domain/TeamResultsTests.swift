//
//  TeamResultsTests.swift
//  FootballDtTests
//

import Testing
@testable import FootballDt

struct TeamResultsTests {
    private func match(_ id: Int, _ status: MatchStatus = .finished, winner: ScoreWinner?, home: Int = 57, away: Int = 61) -> Match {
        var match = Samples.match(id, status: status, homeTeamID: home, awayTeamID: away)
        match.score.winner = winner
        return match
    }
    
    /// API từng báo Arsenal hòa 30 trận, gồm cả 23 trận chưa đá
    @Test func upcomingMatchesAreNotDraws() {
        let server = ResultSet(count: 5, first: "", last: "", wins: 1, draws: 4, losses: 0)
        let result = server.countingResults(of: 57, in: [
            match(1, winner: .home)
            , match(2, winner: .draw)
            , match(3, .timed, winner: nil)
            , match(4, .scheduled, winner: nil)
            , match(5, .inPlay, winner: .draw)
        ])
        #expect(result.wins == 1)
        #expect(result.draws == 1)
        #expect(result.losses == 0)
    }
    
    @Test func awayResultsAreCountedForTheRightTeam() {
        let server = ResultSet(count: 3, first: "", last: "")
        let result = server.countingResults(of: 57, in: [
            match(1, winner: .away, home: 61, away: 57)
            , match(2, .awarded, winner: .away, home: 61, away: 57)
            , match(3, winner: .home, home: 61, away: 57)
        ])
        #expect(result.wins == 2)
        #expect(result.draws == 0)
        #expect(result.losses == 1)
    }
    
    @Test func emptyCoachHasNothingToShow() {
        let empty = Coach(contract: Contract())
        #expect(!empty.hasName)
        #expect(empty.birthDate == "")
        #expect(empty.contractPeriod == "")
        
        let coach = Coach(name: "Coach", contract: Contract(start: "2024-07", until: "2027-06"))
        #expect(coach.hasName)
        #expect(coach.contractPeriod == "07/2024 - 06/2027")
    }
}
