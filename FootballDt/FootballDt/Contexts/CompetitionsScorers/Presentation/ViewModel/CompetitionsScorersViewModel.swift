//
//  CompetitionsScorersViewModel.swift
//  FootballDt
//
//  Created by Macbook on 25/12/25.
//

typealias CompetitionsScorersViewModel = CompetitionContentViewModel<CompetitionsScorers>

extension CompetitionContentViewModel where Content == CompetitionsScorers {
    convenience init(getCompetitionsScorersUserCase: GetCompetitionsScorersUserCase) {
        self.init { try await getCompetitionsScorersUserCase.execute(by: $0, and: Filters(season: nil, limit: 300)) }
    }
}
