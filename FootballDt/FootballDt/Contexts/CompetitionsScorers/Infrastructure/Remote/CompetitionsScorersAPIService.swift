//
//  CompetitionsScorersAPIService.swift
//  FootballDt
//
//  Created by Macbook on 25/12/25.
//
import Networking

class CompetitionsScorersAPIService: FootballAPIClient, CompetitionsScorersRepository {
    func getCompetitionsScorers(by competitionCode: String, and filter: Filters?) async throws -> CompetitionsScorers {
        let response: GetCompetitionsScorersAPIResponse = try await fetch(CompetitionEndpoint<FootballAPIResponse<GetCompetitionsScorersAPIResponse>>.GetScores(competitionCode: competitionCode, filters: filter), cachedAs: .standings)
        
        return response.toDomain()
    }
    
    
}
