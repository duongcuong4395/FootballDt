//
//  MatchesView.swift
//  FootballDt
//
//  Created by Macbook on 6/1/26.
//

//  Refactored main views using shared components
//

import SwiftUI

// MARK: - Matches by Competition View (Refactored)

struct MatchesByCompetitionView: View {
    @EnvironmentObject var matchesByCompetitionVM: MatchesByCompetitionViewModel
    @EnvironmentObject var listCompetitionVM: ListCompetitionViewModel
    @EnvironmentObject var teamVM: TeamViewModel
    @EnvironmentObject var router: FootballDtRouter
    @EnvironmentObject var matchDetailVM: MatchDetailViewModel
    
    @StateObject private var aiAnalysisManager: MatchAIAnalysisManager
    
    init() {
        // Tạo ngay trong StateObject để chỉ chạy một lần, không phải mỗi lần dựng view
        _aiAnalysisManager = StateObject(
            wrappedValue: MatchAIAnalysisManager(aiCoordinator: AIAnalysisCoordinator()))
    }
    
    var body: some View {
        MatchesContainerView(
            viewModel: matchesByCompetitionVM
            , teamVM: teamVM
            , router: router
            , matchDetailVM: matchDetailVM, aiAnalysisManager: aiAnalysisManager
            , onTeamEvent: handleTeamEvent
            , loadAction: loadDataIfNeeded)
    }
    
    private func loadDataIfNeeded() {
        guard case .success(data: let competition) = listCompetitionVM.competitionSelected else { return }
        
        if case .idle = matchesByCompetitionVM.state {
            Task {
                await matchesByCompetitionVM.loadMatches(
                    by: "\(competition.id)",
                    and: nil
                )
            }
        }
    }
    
    private func handleTeamEvent(_ event: ItemEvent<Team>) {
        switch event {
        case .viewDetail(let team):
            teamVM.loadTeamDetail(for: team)
            withAnimation(.spring()) {
                router.navigationTeamDetail()
            }
        default:
            break
        }
    }
}

// MARK: - Matches By Team View (Refactored)

struct MatchesByTeamView: View {
    
    @EnvironmentObject var matchesByTeamVM: MatchesByTeamViewModel
    @EnvironmentObject var teamVM: TeamViewModel
    @EnvironmentObject var router: FootballDtRouter
    @EnvironmentObject var matchDetailVM: MatchDetailViewModel
    
    @StateObject private var aiAnalysisManager: MatchAIAnalysisManager
    
    init() {
        // Tạo ngay trong StateObject để chỉ chạy một lần, không phải mỗi lần dựng view
        _aiAnalysisManager = StateObject(
            wrappedValue: MatchAIAnalysisManager(aiCoordinator: AIAnalysisCoordinator()))
    }
    
    var body: some View {
        MatchesContainerView(
            viewModel: matchesByTeamVM
            , teamVM: teamVM
            , router: router
            , matchDetailVM: matchDetailVM, aiAnalysisManager: aiAnalysisManager
            , onTeamEvent: handleTeamEvent
            , loadAction: loadDataIfNeeded)
    }
    
    private func loadDataIfNeeded() {
        guard let teamID = teamVM.selectedTeam?.id else { return }
        
        if case .idle = matchesByTeamVM.state {
            Task {
                await matchesByTeamVM.loadMatches(
                    by: teamID,
                    and: Filters(competitions: availableCompetitionCodes.joined(separator: ","))
                )
            }
        }
    }
    
    private func handleTeamEvent(_ event: ItemEvent<Team>) {
        switch event {
        case .viewDetail(let team):
            guard team.id != teamVM.selectedTeam?.id else { return }
            
            // reset() đưa cả vị trí tab giải về đầu, vì đội mới có thể ít giải hơn.
            // Về idle thì view tự gọi loadDataIfNeeded() cho đội mới.
            withAnimation(.spring()) {
                teamVM.loadTeamDetail(for: team)
                matchesByTeamVM.reset()
            }
        default:
            break
        }
    }
}

// MARK: Matches By Previous Encounters View

struct MatchesByHeadToHeadView: View {
    @EnvironmentObject var matchesByHeadToHeadVM: MatchesByHeadToHeadViewModel
    @EnvironmentObject var teamVM: TeamViewModel
    @EnvironmentObject var router: FootballDtRouter
    @EnvironmentObject var matchDetailVM: MatchDetailViewModel
    
    @StateObject private var aiAnalysisManager: MatchAIAnalysisManager
    
    init() {
        // Tạo ngay trong StateObject để chỉ chạy một lần, không phải mỗi lần dựng view
        _aiAnalysisManager = StateObject(
            wrappedValue: MatchAIAnalysisManager(aiCoordinator: AIAnalysisCoordinator()))
    }
    
    var body: some View {
        VStack {
            MatchesContainerView(
                viewModel: matchesByHeadToHeadVM
                , teamVM: teamVM
                , router: router
                , matchDetailVM: matchDetailVM
                , aiAnalysisManager: aiAnalysisManager
                , kindMatchView: .NoneAction
                , onTeamEvent: { _ in }
                , loadAction: loadDataIfNeeded)
            
        }
    }
    
    func loadDataIfNeeded() {
        guard case .success(let match) = matchDetailVM.state else { return }
        
        if case .idle = matchesByHeadToHeadVM.state {
            Task {
                await matchesByHeadToHeadVM.getMatchesByHeadToHead(by: match.id, and: nil)
            }
        }
    }
}
