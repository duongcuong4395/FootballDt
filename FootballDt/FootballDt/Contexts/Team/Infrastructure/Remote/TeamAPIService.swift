//
//  TeamAPIService.swift
//  FootballDt
//
//  Created by Macbook on 28/12/25.
//

import Networking


class TeamAPIService: FootballAPIClient, TeamRepository {
    
    
    func getTeamDetail(by teamID: Int) async throws -> Team {
        let response: TeamDTO = try await fetch(TeamEndpoint<FootballAPIResponse<TeamDTO>>.GetTeamDetail(teamID: teamID), cachedAs: .reference)
        
        return response.toDomain()
    }
}
