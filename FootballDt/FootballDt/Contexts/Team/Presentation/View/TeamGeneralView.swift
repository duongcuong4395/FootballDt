//
//  TeamGeneralView.swift
//  FootballDt
//
//  Created by Macbook on 29/12/25.
//

import SwiftUI

struct TeamDetailView: View {
    var team: Team
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 0) {
                    TeamInforView
                    if let coach = team.coach, coach.hasName {
                        VStack(alignment: .leading) {
                            HStack {
                                Image(systemName: "person.bust")
                                    .accessibilityHidden(true)
                                Text("Coach:")
                            }
                            .font(.body.bold())
                            .accessibilityAddTraits(.isHeader)
                            
                            CoachView(coach: coach)
                                .padding(0)
                            Spacer()
                        }
                    }
                }
                
                VStack(alignment: .leading) {
                    
                    Text("Running competitions:")
                        .font(.body.bold())
                        .accessibilityAddTraits(.isHeader)
                    if let runningCompetitions = team.runningCompetitions {
                        HStack(spacing: 30) {
                            ForEach(runningCompetitions, id: \.id) { competition in
                                VStack {
                                    RemoteImageView(urlString: competition.emblem ?? "", size: 50)
                                }
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(competition.name)
                            }
                        }
                        .padding(0)
                    }
                }
                
                Section {
                    Text("Squad:")
                        .font(.body.bold())
                        .accessibilityAddTraits(.isHeader)
                    
                    ListSquadView(listSquad: team.squad ?? [])
                        .padding(0)
                }
                
            }
        }
        .padding(10)
        
    }
    
    var TeamInforView: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                if let area = team.area {
                    AreaItemView(area: area, showName: false, imageSize: 20)
                }
                Text((team.area?.name ?? "").appendingFounded(team.founded))
                    .font(.body.bold())
                Spacer()
            }
            HStack {
                Image(systemName: "mappin.and.ellipse")
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text(team.address ?? "")
                    .font(.caption2)
            }
            .padding(0)
            
            HStack {
                Image(systemName: "sportscourt")
                    .font(.caption2)
                    .accessibilityHidden(true)
                Text(team.venue ?? "")
                    .font(.caption2)
            }
            .padding(0)
            
            
        }
        .accessibilityElement(children: .combine)
    }
}

enum SquadColumn {
    case one
    case two
    case three
    
    var columns: [GridItem] {
        switch self {
        case .one:
            [GridItem()]
        case .two:
            [GridItem(), GridItem()]
        case .three:
            [GridItem(), GridItem(), GridItem()]
        }
    }
}

struct ListSquadView: View {
    var listSquad: [Squad]
    var columns: SquadColumn = .two
    
    var body: some View {
        
        LazyVGrid(columns: columns.columns, alignment: .leading, spacing: 10) {
            ForEach(listSquad, id: \.id) { squad in
                squadView(squad: squad)
            }
        }
        .padding(0)
    }
}

struct squadView: View {
    var squad: Squad
    
    var body: some View {
        VStack(alignment: .leading) {
            VStack {
                Text(squad.name ?? "")
                    .font(.caption.bold())
            }
            
            HStack {
                Image(systemName: "birthday.cake")
                    .accessibilityHidden(true)
                Text(squad.nationality ?? "")
                + Text(verbatim: " (\(DateParser.convert(squad.dateOfBirth ?? "", to: "dd/MM/yyyy")))")
            }
            .font(.caption2)
            
            HStack {
                Image(systemName: "figure.arms.open")
                    .accessibilityHidden(true)
                Text((squad.position ?? "").localizedPosition)
            }
            .font(.caption2)
            
        }
        .padding(0)
        .accessibilityElement(children: .combine)
    }
}


struct CoachView: View {
    var coach: Coach
    
    var body: some View {
        VStack(alignment: .leading) {
            if coach.hasName {
                Text(coach.name ?? "")
                    .font(.caption.bold())
                + Text(verbatim: coach.birthDate.isEmpty ? "" : "(\(coach.birthDate))")
                    .font(.caption2)
                
                if let nationality = coach.nationality, !nationality.isEmpty {
                    HStack {
                        Image(systemName: "map")
                            .font(.caption2)
                        Text(nationality)
                            .font(.caption2)
                    }
                }
                if !coach.contractPeriod.isEmpty {
                    HStack {
                        Image(systemName: "pencil.and.list.clipboard")
                            .font(.caption2)
                        Text(coach.contractPeriod)
                            .font(.caption2)
                    }
                }
            } else {
                Text("No coach information")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(coach.accessibilityText)
    }
}
