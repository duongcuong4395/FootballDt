//
//  LeaderboardViewModel.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

typealias LeaderboardViewModel = CompetitionContentViewModel<Leaderboard>

extension CompetitionContentViewModel where Content == Leaderboard {
    convenience init(getLeaderboardUserCase: GetLeaderboardUserCase) {
        self.init { try await getLeaderboardUserCase.execute(by: $0, and: nil) }
    }
}
