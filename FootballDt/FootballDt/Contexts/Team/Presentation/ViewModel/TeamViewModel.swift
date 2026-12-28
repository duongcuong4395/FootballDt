//
//  TeamViewModel.swift
//  FootballDt
//
//  Created by Macbook on 28/12/25.
//

import SwiftUI


@MainActor
class TeamViewModel: ObservableObject {
    @Published private(set) var teamStatus: ModelsStatus<Team> = .idle
    
    /// Đội đang mở. Có ngay khi bấm, nên header và tab trận không phải chờ tải chi tiết.
    @Published private(set) var selectedTeam: Team?
    
    private var loadTask: Task<Void, Never>?
    
    private var getTeamDetailUserCase: GetTeamDetailUserCase
    
    init(getTeamDetailUserCase: GetTeamDetailUserCase) {
        self.getTeamDetailUserCase = getTeamDetailUserCase
    }
    
    /// Tải chi tiết đội, bỏ lần tải trước nếu còn chạy
    func loadTeamDetail(for team: Team) {
        loadTask?.cancel()
        selectedTeam = team
        
        guard let teamID = team.id else {
            teamStatus = .failure(error: "This team is not available.")
            return
        }
        
        teamStatus = .loading
        loadTask = Task {
            do {
                let detail = try await getTeamDetailUserCase.execute(by: teamID)
                guard !Task.isCancelled else { return }
                selectedTeam = detail
                teamStatus = .success(data: detail)
            } catch {
                guard !Task.isCancelled else { return }
                teamStatus = .failure(error: error.localizedDescription)
            }
        }
    }
    
    func retry() {
        guard let selectedTeam else { return }
        loadTeamDetail(for: selectedTeam)
    }
    
    /// Dùng khi đã có sẵn chi tiết đội
    func setTeam(by team: Team) {
        loadTask?.cancel()
        selectedTeam = team
        teamStatus = .success(data: team)
    }
    
    func resetAll() {
        loadTask?.cancel()
        selectedTeam = nil
        teamStatus = .idle
    }
}





import StateManagementKit
@MainActor
class MatchesGeneralViewModel: StateStore<Match> {
    
    
    func setUpMatches(by matches: [Match]) {
        setState(.success(matches))
    }
    
    func toggleLike(matchId: Int) {
        guard let match = model(withId: matchId) else { return }
        // Update UI
        update(matchId, keyPath: \.like, value: !match.like)
    }
}
