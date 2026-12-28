//
//  CompetitionsTeamsAPIService.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import Networking

class CompetitionsTeamsAPIService: FootballAPIClient, CompetitionsTeamsRepository {
    func getCompetitionsTeams(by competitionCode: String, and season: String?) async throws -> CompetitionsTeams {
        let response: GetCompetitionsTeamsAPIResponse = try await fetch(CompetitionEndpoint<FootballAPIResponse<GetCompetitionsTeamsAPIResponse>>.GetTeams(competitionCode: competitionCode, season: season), cachedAs: .reference)
        
        return response.toDomain()
    }
    
    
}
