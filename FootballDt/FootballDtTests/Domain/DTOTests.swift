//
//  DTOTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Đọc JSON của API")
struct DTOTests {
    
    @Test("Trận đang đá có tỷ số dù chưa có đội thắng")
    func liveMatch() throws {
        let match = try decode(MatchDTO.self, Samples.matchJSON(id: 7, status: "IN_PLAY", home: 2, away: 1)).toDomain()
        
        #expect(match.id == 7)
        #expect(match.isLive)
        #expect(match.hasScore)
        #expect(!match.score.isDecided)
        #expect(match.score.totalGoals == 3)
        #expect(match.homeTeam.displayName == "Arsenal")
        #expect(match.awayTeam.displayName == "Chelsea")
        #expect(match.competition.code == "PL")
    }
    
    @Test("Trận chưa đá không có tỷ số")
    func upcomingMatch() throws {
        let match = try decode(MatchDTO.self, Samples.matchJSON()).toDomain()
        #expect(match.isUpcoming)
        #expect(!match.hasScore)
    }
    
    @Test("Danh sách trận rỗng: API bỏ trường first và last")
    func emptyResultSet() throws {
        let response = try decode(MatchesByTeamAPIResponse.self, #"{"resultSet": {"count": 0}, "matches": []}"#).toDomain()
        #expect(response.matches?.isEmpty == true)
        #expect(response.resultSet?.fromDateToDate == "")
    }
    
    @Test("Bảng xếp hạng nằm trong standings và table")
    func standings() throws {
        let leaderboard = try decode(GetLeaderboardAPIResponse.self, """
        {"standings": [{"stage": "REGULAR_SEASON", "type": "TOTAL", "table": [
          {"position": 1, "team": {"id": 57, "name": "Arsenal FC"}, "playedGames": 17, "won": 12, "draw": 3, "lost": 2,
           "points": 39, "goalsFor": 35, "goalsAgainst": 12, "goalDifference": 23}
        ]}]}
        """).toDomain()
        
        let rank = try #require(leaderboard.rankings?.first?.rankings.first)
        #expect(rank.position == 1)
        #expect(rank.points == 39)
        #expect(rank.goalDifference == 23)
        #expect(rank.team.id == 57)
    }
    
    @Test("Khu vực dùng khóa parentAreaId")
    func parentArea() throws {
        let area = try decode(AreaDTO.self, #"{"id": 2072, "name": "England", "parentAreaId": 2077}"#).toDomain()
        #expect(area.parentAreaID == 2077)
    }
    
    // Danh sách theo https://docs.football-data.org/general/v4/lookup_tables.html
    @Test("Đọc được các trạng thái trận của API", arguments: [
        "SCHEDULED", "TIMED", "IN_PLAY", "PAUSED", "EXTRA_TIME", "PENALTY_SHOOTOUT", "FINISHED", "SUSPENDED", "POSTPONED", "CANCELLED", "AWARDED"
    ])
    func matchStatus(status: String) throws {
        #expect(try decode(MatchDTO.self, Samples.matchJSON(status: status)).status.rawValue == status)
    }
    
    @Test("Trận đang đá hiệp phụ hoặc luân lưu không làm hỏng cả danh sách", arguments: ["EXTRA_TIME", "PENALTY_SHOOTOUT"])
    func extraTimeStatus(status: String) throws {
        let json = #"{"matches": [\#(Samples.matchJSON(id: 1)), \#(Samples.matchJSON(id: 2, status: status, home: 1, away: 1))]}"#
        let matches = try decode(MatchesByCompetitionAPIResponse.self, json).toDomain().matches
        
        #expect(matches.count == 2)
        let match = try #require(matches.first { $0.id == 2 })
        #expect(match.isLive)
        #expect(match.hasScore)
        #expect(!match.isUpcoming)
        #expect(!match.isFinished)
    }
}
