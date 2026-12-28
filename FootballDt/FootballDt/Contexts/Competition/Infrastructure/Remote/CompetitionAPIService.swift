//
//  CompetitionAPIService.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import Networking

class CompetitionAPIService: FootballAPIClient, CompetitionRepository {
    
    func getAllCompetition() async throws -> [Competition] {
        let response: GetAllCompetitionAPIResponse = try await fetch(CompetitionEndpoint<FootballAPIResponse<GetAllCompetitionAPIResponse>>.GetAllCompetition, cachedAs: .reference)
        
        guard let competitions = response.competitions else { return [] }
        
        return competitions.map { $0.toDomain() }
    }
}


