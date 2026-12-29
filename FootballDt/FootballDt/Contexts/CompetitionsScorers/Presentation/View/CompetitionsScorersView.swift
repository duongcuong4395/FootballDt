//
//  CompetitionsScorersView.swift
//  FootballDt
//
//  Created by Macbook on 25/12/25.
//

import SwiftUI

struct CompetitionScorersView: View {
    @EnvironmentObject var competitionScorersVM: CompetitionsScorersViewModel
    @EnvironmentObject var listCompetitionVM: ListCompetitionViewModel
    
    var body: some View {
        VStack {
            switch competitionScorersVM.state {
            case .idle:
                Color.clear.onAppear{ loadDataIfNeeded() }
            case .loading:
                ProgressView("Loading scorers...")
            case .success(let data):
                if let scorers = data.scorers, !scorers.isEmpty {
                    ListScorerView(scorers: scorers)
                } else {
                    EmptyStateView(message: "No scorers found")
                }
            case .failure(let error, _):
                ErrorView(error: error.localizedDescription) {
                    loadData()
                }
            }
        }
    }
    
    func loadDataIfNeeded() {
        guard competitionScorersVM.state.isIdle else { return }
        loadData()
    }
    
    /// Tải bất kể trạng thái hiện tại, dùng cho Retry
    private func loadData() {
        guard case .success(let competition) = listCompetitionVM.competitionSelected else { return }
        
        Task {
            await competitionScorersVM.load(competitionCode: competition.code ?? "")
        }
    }
}

struct ListScorerView: View {
    var scorers: [Scorer]
    
    var columns: [GridItem] = [
        GridItem(.flexible(minimum: 50, maximum: .infinity)),
        GridItem(.fixed(60)),
        GridItem(.fixed(40)),
        GridItem(.fixed(40))
    ]
    
    /// Vị trí các dòng đã xuất hiện, dùng cho hiệu ứng trượt
    @State private var shownIndexes: Set<Int> = []
    
    private let pagination = PaginationConfiguration(pageSize: 10)
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        
        PaginatedGrid(
            dataSource: InMemoryDataSource(items: scorers)
            , columns: columns
            , configuration: pagination
            , header: getHeaderView
            , content: getItemView
        )
        
    }
    
    @ViewBuilder
    func getItemView(scorer: Scorer) -> some View {
        
        if let index = scorers.firstIndex(where: { $0.id == scorer.id })  {
            ScorerItemView(
                scorer: scorer
                , isVisible: .constant(shownIndexes.contains(index))
                , delay: Double(pagination.positionInPage(of: index)) * 0.03)
            .onAppear{
                withAnimation {
                    _ = shownIndexes.insert(index)
                }
            }
        }
    }
    
    
    @ViewBuilder
    func getHeaderView() -> AnyView {
        AnyView(Group{
            Text("Team")
            Text("Penalties")
            Text("Assists")
            Text("Goals")
        }
            .font(.caption2.bold())
            // Tiếng Việt dài hơn, thu nhỏ một chút để không xuống dòng
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            // Mỗi dòng đã đọc tên cột kèm số
            .accessibilityHidden(true))
    }
}

struct ScorerItemView: View {
    var scorer: Scorer
    
    @Binding var isVisible: Bool
    var delay: Double
    
    var body: some View {
        Group {
            VStack(alignment: .leading, spacing: 5) {
                PlayerItemForScorerView(player: scorer.player)
                    .padding(0)
                TeamItemForScorerView(team: scorer.team)
                    .padding(0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(scorer.accessibilityText)
            
            Group {
                Text("\(scorer.penalties ?? 0)").font(.caption)
                Text("\(scorer.assists ?? 0)").font(.caption)
                Text("\(scorer.goals)").font(.caption.bold())
            }
            .accessibilityHidden(true)
        }
        .slideInEffect(isVisible: $isVisible, delay: delay, direction: .leftToRight)
    }
}


struct PlayerItemForScorerView: View {
    var player: Player
    
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(player.name)
                    .font(.body.bold())
            }
            HStack {
                Image(systemName: "birthday.cake")
                    .font(.caption)
                Text(player.nationality)
                    .font(.caption)
                + Text(verbatim: " (\(player.birthDate))")
                    .font(.caption)
            }
            HStack{
                Image(systemName: "figure.arms.open") 
                    .font(.caption)
                Text(player.section.localizedPosition)
                    .font(.caption)
            }
            
        }
        
        
    }
}
