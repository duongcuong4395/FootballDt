//
//  MatchesViewModel.swift
//  FootballDt
//
//  Created by Macbook on 14/1/26.
//

import SwiftUI
import StateManagementKit

// MARK: - Concrete Implementation: CompetitionMatchesViewModel

@MainActor
class MatchesByCompetitionViewModel: BaseMatchesViewModel {
    
    private var fetchMatchesByCompetitionUseCase: FetchMatchesByCompetitionUseCase
    private var currentCompetitionID: String?
    private var currentSeason: String?
    
    init(fetchMatchesByCompetitionUseCase: FetchMatchesByCompetitionUseCase) {
        self.fetchMatchesByCompetitionUseCase = fetchMatchesByCompetitionUseCase
        super.init()
    }
    
    func loadMatches(by competitionID: String, and season: String?) async {
        self.currentCompetitionID = competitionID
        self.currentSeason = season
        
        let dataSource = CompetitionMatchesDataSource(
            useCase: fetchMatchesByCompetitionUseCase,
            competitionID: competitionID,
            season: season
        )
        
        await loadMatchesGrouped(dataSource: dataSource)
    }
}

// MARK: - Concrete Implementation: MatchesByTeamViewModel

@MainActor
class MatchesByTeamViewModel: BaseMatchesViewModel {
    
    private var fetchMatchesByTeamUseCase: FetchMatchesByTeamUseCase
    private var currentTeamID: Int?
    private var currentFilters: Filters?
    
    init(fetchMatchesByTeamUseCase: FetchMatchesByTeamUseCase) {
        self.fetchMatchesByTeamUseCase = fetchMatchesByTeamUseCase
        super.init()
    }
    
    func loadMatches(by teamID: Int, and filters: Filters?) async {
        self.currentTeamID = teamID
        self.currentFilters = filters
        
        let dataSource = TeamMatchesDataSource(
            useCase: fetchMatchesByTeamUseCase,
            teamID: teamID,
            filters: filters
        )
        
        await loadMatchesGrouped(dataSource: dataSource)
    }
    
    func resetAll() {
        reset()
    }
    
}

// MARK: - Data Source Implementations

struct CompetitionMatchesDataSource: MatchesDataSource {
    
    let useCase: FetchMatchesByCompetitionUseCase
    let competitionID: String
    let season: String?
    
    func fetchMatches() async throws -> Matches {
        let data = try await useCase.execute(by: competitionID, and: season)
        return Matches(
            filters: data.filters
            , resultSet: data.resultSet
            , competition: data.competition
            , matches: data.matches
            , order: .oldestFirst
        )
    }
}

struct TeamMatchesDataSource: MatchesDataSource {
    let useCase: FetchMatchesByTeamUseCase
    let teamID: Int
    let filters: Filters?
    
    func fetchMatches() async throws -> Matches {
        let data = try await useCase.execute(by: teamID, and: filters)
        let matches = data.matches ?? []
        return Matches(
            filters: data.filters
            , resultSet: data.resultSet?.countingResults(of: teamID, in: matches)
            , matches: matches
            , order: .oldestFirst
        )
    }
}

// MARK: - Concrete Implementation: MatchDetailViewModel

class MatchDetailViewModel: SingleStateStore<Match> {}

@MainActor
class MatchesByHeadToHeadViewModel: BaseMatchesViewModel {
    let fetchMatchesByHeadToHeadUC: FetchMatchesByHeadToHeadUseCase
    private let getTeamDetailUserCase: GetTeamDetailUserCase
    
    /// Chi tiết hai đội của trận, dùng cho tab Information
    @Published private(set) var teamsStatus: AsyncState<(home: Team, away: Team)> = .idle
    
    init(
        fetchMatchesByHeadToHeadUC: FetchMatchesByHeadToHeadUseCase
        , getTeamDetailUserCase: GetTeamDetailUserCase
    ) {
        self.fetchMatchesByHeadToHeadUC = fetchMatchesByHeadToHeadUC
        self.getTeamDetailUserCase = getTeamDetailUserCase
    }
    
    func loadTeams(for match: Match) async {
        guard !teamsStatus.isLoading else { return }
        
        guard let homeTeamID = match.homeTeam.id, let awayTeamID = match.awayTeam.id else {
            teamsStatus = .failure(.unknown(String(localized: "The teams for this match are not confirmed yet.")))
            return
        }
        
        teamsStatus = .loading(previous: nil)
        do {
            async let home = getTeamDetailUserCase.execute(by: homeTeamID)
            async let away = getTeamDetailUserCase.execute(by: awayTeamID)
            teamsStatus = .success((home: try await home, away: try await away))
        } catch {
            teamsStatus = .failure(.unknown(error.localizedDescription))
        }
    }
    
    func getMatchesByHeadToHead(by matchID: Int, and filters: Filters?) async {
        let dataSource = MatchesByHeadToHeadDataSource(
            useCase: fetchMatchesByHeadToHeadUC,
            matchID: matchID,
            filters: filters
        )
        
        await loadMatchesGrouped(dataSource: dataSource)
    }
}

struct MatchesByHeadToHeadDataSource: MatchesDataSource {
    let useCase: FetchMatchesByHeadToHeadUseCase
    let matchID: Int
    let filters: Filters?
    
    func fetchMatches() async throws -> Matches {
        let data = try await useCase.execute(by: matchID, and: filters)
        return Matches(
            filters: data.filters
            , resultSet: data.resultSet
            , aggregates: data.aggregates
            , matches: data.matches ?? []
        )
    }
}
