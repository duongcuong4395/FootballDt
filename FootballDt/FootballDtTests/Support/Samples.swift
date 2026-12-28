//
//  Samples.swift
//  FootballDtTests
//

import Foundation
@testable import FootballDt

/// Dữ liệu mẫu, chỉ cần truyền phần mà test quan tâm
enum Samples {
    static let premierLeague = Competition(id: 2021, name: "Premier League", code: "PL")
    static let championsLeague = Competition(id: 2001, name: "UEFA Champions League", code: "CL")
    
    static func team(_ id: Int?, name: String? = "Arsenal FC", shortName: String? = "Arsenal", founded: Int? = nil) -> Team {
        Team(id: id, name: name, shortName: shortName, founded: founded)
    }
    
    static func match(
        _ id: Int
        , date: String = "2026-08-21T19:00:00Z"
        , competition: Competition = premierLeague
        , status: MatchStatus = .timed
        , home: Int? = nil
        , away: Int? = nil
        , homeTeamID: Int? = 57
        , awayTeamID: Int? = 61
    ) -> Match {
        Match(
            id: id
            , area: Area(id: 2072, name: "England")
            , competition: competition
            , season: Season(id: 1, startDate: "2026-08-21", endDate: "2027-05-30")
            , utcDate: date
            , status: status
            , lastUpdated: date
            , homeTeam: team(homeTeamID)
            , awayTeam: team(awayTeamID, name: "Chelsea FC", shortName: "Chelsea")
            , score: Score(
                fullTime: TeamScore(home: home, away: away)
                , halfTime: TeamScore(home: nil, away: nil)
            )
            , odds: Odds()
            , referees: []
        )
    }
    
    /// Một trận theo đúng dạng football-data.org trả về
    static func matchJSON(id: Int = 1, status: String = "TIMED", winner: String? = nil, home: Int? = nil, away: Int? = nil) -> String {
        func json(_ value: Int?) -> String { value.map(String.init) ?? "null" }
        let winnerJSON = winner.map { "\"\($0)\"" } ?? "null"
        return """
        {
          "area": {"id": 2072, "name": "England", "code": "ENG", "flag": null},
          "competition": {"id": 2021, "name": "Premier League", "code": "PL", "type": "LEAGUE", "emblem": null},
          "season": {"id": 1, "startDate": "2026-08-21", "endDate": "2027-05-30", "currentMatchday": 17, "winner": null},
          "id": \(id),
          "utcDate": "2026-12-26T15:00:00Z",
          "status": "\(status)",
          "matchday": 17,
          "stage": "REGULAR_SEASON",
          "group": null,
          "lastUpdated": "2026-12-26T17:00:00Z",
          "homeTeam": {"id": 57, "name": "Arsenal FC", "shortName": "Arsenal", "tla": "ARS", "crest": null},
          "awayTeam": {"id": 61, "name": "Chelsea FC", "shortName": "Chelsea", "tla": "CHE", "crest": null},
          "score": {
            "winner": \(winnerJSON),
            "duration": "REGULAR",
            "fullTime": {"home": \(json(home)), "away": \(json(away))},
            "halfTime": {"home": null, "away": null}
          },
          "odds": {"msg": "Activate Odds-Package in User-Panel to retrieve odds."},
          "referees": []
        }
        """
    }
}

func decode<Value: Decodable>(_ type: Value.Type = Value.self, _ json: String) throws -> Value {
    try JSONDecoder().decode(type, from: Data(json.utf8))
}
