//
//  LeaderboardViewModel.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI

@MainActor
class LeaderboardViewModel: ObservableObject {
    
    @Published var leaderboardStatus: ModelsStatus<Leaderboard> = .idle
    
    // MARK: UserCase
    private var getLeaderboardUserCase: GetLeaderboardUserCase

    /// Id của request mới nhất. Kết quả mang id cũ sẽ bị bỏ qua.
    private var currentRequestID = UUID()
    
    init(getLeaderboardUserCase: GetLeaderboardUserCase) {
        self.getLeaderboardUserCase = getLeaderboardUserCase
    }
    
    func getLeaderboard(by competitionCode: String, and season: String?) async {
        let requestID = UUID()
        currentRequestID = requestID
        leaderboardStatus = .loading
        
        do {
            let data = try await getLeaderboardUserCase.execute(by: competitionCode, and: season)
            guard requestID == currentRequestID else { return }
            leaderboardStatus = .success(data: data)
        } catch {
            guard requestID == currentRequestID else { return }
            leaderboardStatus = .failure(error: error.localizedDescription)
        }
    }
    
    func reset() {
        currentRequestID = UUID()
        self.leaderboardStatus = .idle
    }
}
