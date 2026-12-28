//
//  LeaderboardAPIService.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import Networking

class LeaderboardAPIService: FootballAPIClient, LeaderboardRepository {
    func getLeaderboard(by competitionCode: String, and season: String?) async throws -> Leaderboard {
        let response: GetLeaderboardAPIResponse = try await fetch(CompetitionEndpoint<FootballAPIResponse<GetLeaderboardAPIResponse>>.GetLeaderboard(competitionCode: competitionCode, season: season), cachedAs: .standings)
        
        //guard let rankings = response.rankings else { return Leaderboard() }
        
        return response.toDomain()
    }
    
    
}
