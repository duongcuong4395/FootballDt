//
//  CompetitionsTeamsViewModel.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI

@MainActor
class CompetitionsTeamsViewModel: ObservableObject {
    @Published var competitionsTeamsStatus: ModelsStatus<CompetitionsTeams> = .idle
    
    private var getCompetitionsTeamsUserCase: GetCompetitionsTeamsUserCase

    /// Id của request mới nhất. Kết quả mang id cũ sẽ bị bỏ qua.
    private var currentRequestID = UUID()
    
    init(getCompetitionsTeamsUserCase: GetCompetitionsTeamsUserCase) {
        self.getCompetitionsTeamsUserCase = getCompetitionsTeamsUserCase
    }
    
    func getCompetitionsTeams(by competitionCode: String, and season: String?) async {
        let requestID = UUID()
        currentRequestID = requestID
        competitionsTeamsStatus = .loading
        
        do {
            let data = try await getCompetitionsTeamsUserCase.execute(by: competitionCode, and: season)
            guard requestID == currentRequestID else { return }
            competitionsTeamsStatus = .success(data: data)
        } catch {
            guard requestID == currentRequestID else { return }
            competitionsTeamsStatus = .failure(error: error.localizedDescription)
        }
    }
    
    func reset() {
        currentRequestID = UUID()
        self.competitionsTeamsStatus = .idle
    }
}
