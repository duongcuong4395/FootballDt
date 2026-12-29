//
//  DomainTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Quy tắc của domain")
struct DomainTests {
    
    @Test("Chỉ gửi lên API những bộ lọc có giá trị")
    func filterParams() {
        let params = Filters(season: "2026", limit: 10, competitions: "PL,CL").toParams()
        #expect(params["season"] as? String == "2026")
        #expect(params["limit"] as? Int == 10)
        #expect(params["competitions"] as? String == "PL,CL")
        
        #expect(Filters().toParams().isEmpty)
    }
    
    @Test("Sắp xếp trận theo ngày")
    func matchOrder() {
        let matches = [
            Samples.match(2, date: "2026-12-26T15:00:00Z")
            , Samples.match(3, date: "2027-05-30T15:00:00Z")
            , Samples.match(1, date: "2026-08-21T19:00:00Z")
        ]
        #expect(Matches(matches: matches, order: .oldestFirst).matches.map(\.id) == [1, 2, 3])
        #expect(Matches(matches: matches, order: .newestFirst).matches.map(\.id) == [3, 2, 1])
    }
    
    @Test("Nhóm theo giải, giải xếp theo tên và trận giữ thứ tự")
    func groupedByCompetition() {
        let groups = [
            Samples.match(1, competition: Samples.championsLeague)
            , Samples.match(2)
            , Samples.match(3, competition: Samples.championsLeague)
        ].groupedByCompetition()
        
        #expect(groups.map(\.competition.name) == ["Premier League", "UEFA Champions League"])
        #expect(groups.last?.matches?.map(\.id) == [1, 3])
    }
    
    @Test("Tỷ số 0 - 0 vẫn là có tỷ số")
    func hasScore() {
        #expect(Samples.match(1, home: 0, away: 0).hasScore)
        #expect(!Samples.match(1).hasScore)
    }
    
    @Test("Tên đội kèm năm thành lập")
    func teamName() {
        #expect(Samples.team(1, founded: 1886).displayNameWithFounded == "Arsenal (1886)")
        #expect(Samples.team(1).displayNameWithFounded == "Arsenal")
        #expect(Samples.team(1, shortName: nil).displayName == "Arsenal FC")
        #expect(Samples.team(1, name: nil, shortName: nil).displayName == "")
    }
    
    @Test("Phần trăm đối đầu, không chia cho 0")
    func aggregates() {
        let aggregates = Aggregates(
            numberOfMatches: 10
            , totalGoals: 25
            , homeTeam: AggregatesTeam(id: 1, name: "A", wins: 5, draws: 2, losses: 3)
            , awayTeam: AggregatesTeam(id: 2, name: "B", wins: 3, draws: 2, losses: 5)
        )
        #expect(aggregates.homeWinPercentage == 50)
        #expect(aggregates.drawPercentage == 20)
        #expect(aggregates.awayWinPercentage == 30)
        #expect(Aggregates().homeWinPercentage == 0)
        #expect(AggregatesTeam().winPercentage == 0)
    }
}

@Suite("Đọc ngày")
struct DateParserTests {
    
    @Test("Đọc cả bốn dạng ngày của API", arguments: [
        ("2026-12-26T15:00:00Z", 1_798_297_200.0)
        , ("2026-12-26T15:00:00.500Z", 1_798_297_200.5)
        , ("2026-12-26", 1_798_243_200.0)
        , ("2026-12", 1_796_083_200.0)
    ])
    func parse(raw: String, timestamp: TimeInterval) throws {
        let date = try #require(DateParser.parse(raw))
        #expect(abs(date.timeIntervalSince1970 - timestamp) < 0.001)
    }
    
    @Test("Chuỗi không phải ngày trả về rỗng", arguments: ["", "TBD", "26/12/2026"])
    func invalid(raw: String) {
        #expect(DateParser.parse(raw) == nil)
        #expect(DateParser.convert(raw, to: "dd/MM/yyyy") == "")
    }
}
