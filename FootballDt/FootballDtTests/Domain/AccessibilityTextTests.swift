//
//  AccessibilityTextTests.swift
//  FootballDtTests
//

import Testing
@testable import FootballDt

struct AccessibilityTextTests {
    @Test func finishedMatchReadsBothScores() {
        let match = Samples.match(1, status: .finished, home: 2, away: 1)
        #expect(match.accessibilityText == "Arsenal 2, Chelsea 1, \(match.eventTime)")
    }
    
    @Test func upcomingMatchReadsNoScore() {
        let match = Samples.match(1)
        #expect(match.accessibilityText == "Arsenal versus Chelsea, \(match.eventTime)")
    }
    
    @Test func rankReadsTheNameOfEachNumber() {
        let rank = Rank(
            position: 1, team: Samples.team(57), playedGames: 17, form: nil
            , won: 11, draw: 5, lost: 1, points: 38, goalsFor: 30, goalsAgainst: 9, goalDifference: 21)
        #expect(rank.accessibilityText == "1, Arsenal, points 38, won 11, drawn 5, lost 1")
    }
    
    @Test func scorerSkipsMissingDetails() {
        let player = Player(
            id: 1, name: "Bukayo Saka", firstName: "Bukayo", lastName: "Saka", dateOfBirth: "2001-09-05"
            , nationality: "England", section: "", lastUpdated: "")
        let scorer = Scorer(player: player, team: Samples.team(57), playedMatches: 17, goals: 9, assists: nil, penalties: 2)
        #expect(scorer.accessibilityText == "Bukayo Saka, England, Arsenal, goals 9, assists 0, penalties 2")
    }
    
    @Test func coachSkipsMissingDetails() {
        #expect(Coach(name: "Roberto De Zerbi", nationality: "Italy").accessibilityText == "Roberto De Zerbi, Italy")
        #expect(Coach().accessibilityText == "No coach information")
    }
}
