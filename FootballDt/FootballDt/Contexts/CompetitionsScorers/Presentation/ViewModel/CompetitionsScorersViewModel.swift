//
//  CompetitionsScorersViewModel.swift
//  FootballDt
//
//  Created by Macbook on 25/12/25.
//

import SwiftUI

@MainActor
class CompetitionsScorersViewModel: ObservableObject {
    @Published var competitionsScorersStatus: ModelsStatus<CompetitionsScorers> = .idle
    
    private var getCompetitionsScorersUserCase: GetCompetitionsScorersUserCase

    /// Id của request mới nhất. Kết quả mang id cũ sẽ bị bỏ qua.
    private var currentRequestID = UUID()
    
    init(getCompetitionsScorersUserCase: GetCompetitionsScorersUserCase) {
        self.getCompetitionsScorersUserCase = getCompetitionsScorersUserCase
    }
    
    func getCompetitionsScorers(by competitionCode: String, and filter: Filters?) async {
        let requestID = UUID()
        currentRequestID = requestID
        competitionsScorersStatus = .loading
        
        do {
            let data = try await getCompetitionsScorersUserCase.execute(by: competitionCode, and: filter)
            guard requestID == currentRequestID else { return }
            competitionsScorersStatus = .success(data: data)
        } catch {
            guard requestID == currentRequestID else { return }
            competitionsScorersStatus = .failure(error: error.localizedDescription)
        }
    }
    
    func reset() {
        currentRequestID = UUID()
        self.competitionsScorersStatus = .idle
    }
}
