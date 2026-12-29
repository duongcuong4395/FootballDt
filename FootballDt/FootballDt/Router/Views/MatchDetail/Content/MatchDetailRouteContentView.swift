//
//  MatchDetailRouteContentView.swift
//  FootballDt
//
//  Created by Macbook on 8/1/26.
//

import SwiftUI



struct Head2HeadDetailView: View {
    @EnvironmentObject var matchDetailVM: MatchDetailViewModel
    @EnvironmentObject var matchesByHeadToHeadVM: MatchesByHeadToHeadViewModel
    
    var body: some View {
        switch matchesByHeadToHeadVM.teamsStatus {
        case .idle:
            Color.clear.onAppear { loadTeams() }
        case .loading:
            ProgressView("Loading teams...")
        case .success(let teams):
            HStack {
                TeamDetailByMatch(team: teams.home)
                TeamDetailByMatch(team: teams.away)
            }
        case .failure(let error, _):
            ErrorView(error: error.localizedDescription) { loadTeams() }
        }
    }
    
    private func loadTeams() {
        guard case .success(let match) = matchDetailVM.state else { return }
        Task { await matchesByHeadToHeadVM.loadTeams(for: match) }
    }
}

struct TeamDetailByMatch: View {
    var team: Team
    
    var body: some View {
        VStack {
            if let coach = team.coach {
                CoachView(coach: coach)
                    .accessibilityLabel(Text(verbatim: "\(team.displayName), \(coach.accessibilityText)"))
            }
            ScrollView(showsIndicators: false) {
                if let squad = team.squad {
                    ListSquadView(listSquad: squad, columns: .one)
                }
            }
        }
        // Đọc hết cột của một đội rồi mới sang đội kia
        .accessibilityElement(children: .contain)
    }
}
