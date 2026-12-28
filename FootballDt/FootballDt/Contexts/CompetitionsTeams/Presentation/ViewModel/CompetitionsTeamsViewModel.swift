//
//  CompetitionsTeamsViewModel.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

typealias CompetitionsTeamsViewModel = CompetitionContentViewModel<CompetitionsTeams>

extension CompetitionContentViewModel where Content == CompetitionsTeams {
    convenience init(getCompetitionsTeamsUserCase: GetCompetitionsTeamsUserCase) {
        self.init { try await getCompetitionsTeamsUserCase.execute(by: $0, and: nil) }
    }
}
