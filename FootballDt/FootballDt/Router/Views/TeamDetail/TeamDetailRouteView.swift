//
//  TeamDetailRouteView.swift
//  FootballDt
//
//  Created by Macbook on 28/12/25.
//

import SwiftUI

struct TeamDetailRouteView: View {
    
    @State var menu: TeamDetailRouteMenu = .General
    
    var body: some View {
        RouteGenericView(
            headerView: TeamDetailRouteHeaderView()
            , contentView: RouteContentView(menu: $menu, animationMenuName: menu.name)
        )
        .backgroundOfPage(by: .Gradient)
    }
}

struct TeamDetailRouteHeaderView: View {
    @EnvironmentObject var router: FootballDtRouter
    @EnvironmentObject var teamVM: TeamViewModel
    @EnvironmentObject var matchesByTeamVM: MatchesByTeamViewModel
    
    var body: some View {
        // Luôn có nút Back, kể cả khi tải chi tiết đội bị lỗi
        RouteHeaderView(
            backRouteAction: backRoute
            , contentView: headerContentView)
    }
    
    func backRoute() {
        matchesByTeamVM.resetAll()
        teamVM.resetAll()
        router.pop()
    }
    
    @ViewBuilder
    private var headerContentView: some View {
        if let team = teamVM.selectedTeam {
            getTeamItemHeaderView(by: team)
        }
    }
    
    @ViewBuilder
    func getTeamItemHeaderView(by team: Team) -> some View {
        HStack {
            RemoteImageView(urlString: team.crest, size: 40)
            VStack(alignment: .leading) {
                Text(team.shortName ?? "")
                    .font(.body.bold())
                    .accessibilityAddTraits(.isHeader)
                
            }
        }
    }
}

struct TeamDetailGeneralView: View {
    @EnvironmentObject var teamVM: TeamViewModel
    var body: some View {
        switch teamVM.teamStatus {
        case .idle:
            Color.clear
        case .loading:
            ProgressView("Loading team...")
        case .success(let team):
            TeamDetailView(team: team)
        case .failure(let error, _):
            ErrorView(error: error.localizedDescription) {
                teamVM.retry()
            }
        }
    }
}
