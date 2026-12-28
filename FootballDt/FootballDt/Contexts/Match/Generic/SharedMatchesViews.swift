//
//  SharedMatchesViews.swift
//  FootballDt
//
//  Created by Macbook on 6/1/26.
//
//  Shared UI components for displaying matches
//

import SwiftUI
import StateManagementKit

enum KindTeam {
    case AwayTeam
    case HomeTeam
}

enum KindMatchView {
    case NoneAction
    case FullActions
}

// MARK: - Generic Matches Container View

struct MatchesContainerView<VM: BaseMatchesViewModel>: View {
    @ObservedObject var viewModel: VM
    
    @ObservedObject var teamVM: TeamViewModel
    @ObservedObject var router: FootballDtRouter
    @ObservedObject var matchDetailVM: MatchDetailViewModel
    
    @StateObject var aiAnalysisManager: MatchAIAnalysisManager
    
    var kindMatchView: KindMatchView = .FullActions
    var onTeamEvent: (ItemEvent<Team>) -> Void
    var loadAction: () -> Void
    
    @Environment(\.colorScheme) var colorScheme
    @Namespace var animation
    
    var body: some View {
        VStack {
            switch viewModel.state {
            case .idle:
                Color.clear.onAppear {
                    print("📱 View appeared - loading...")
                    loadAction()
                }
                
            case .loading(previous: _):
                ProgressView("Loading matches...")
                      .onAppear { print("⏳ Loading state") }
                
            case .success(let matches):
                MatchesSuccessView(
                    viewModel: viewModel,
                    matches: matches
                    , kindMatchView: kindMatchView,
                    onTeamEvent: onTeamEvent,
                    onMatchEvent: handleMatchEvent, // onMatchEvent
                    onConfigureAI: { aiAnalysisManager.showAIConfigSheet = true }
                )
                .sheet(isPresented: $aiAnalysisManager.showAnalysisView) {
                    aiAnalysisManager.selectedMatchForAnalysis = nil
                    aiAnalysisManager.matchesByHeadToHead = nil
                } content: {
                    if let match = aiAnalysisManager.selectedMatchForAnalysis {
                        if #available(iOS 17.0, *) {
                            UnifiedAnalysisView(
                                match: match,
                                matchesByHeadToHead: aiAnalysisManager.matchesByHeadToHead,
                                coordinator: aiAnalysisManager.aiCoordinator
                            )
                        } else {
                            aiAnalysisManager.iOSVersionWarningView
                        }
                    }
                }
                .sheet(isPresented: $aiAnalysisManager.showAIConfigSheet) {
                    if #available(iOS 17.0, *) {
                        AIConfigurationSheet(coordinator: aiAnalysisManager.aiCoordinator)
                    }
                }
                .overlay {
                    if aiAnalysisManager.isLoadingEncounters {
                        aiAnalysisManager.loadingOverlay
                    }
                }
                .onAppear { print("✅ Success with \(matches.count) matches") }
                
            case .failure(let error, previous: _):
                ErrorView(error: error.localizedDescription) {
                    // Về idle, nhánh .idle ở trên sẽ gọi loadAction()
                    viewModel.reset()
                }
                .onAppear { print("❌ Error: \(error.localizedDescription)") }

            }
        }
    }
    
    private func handleMatchEvent(_ event: ItemEvent<Match>) {
        switch event {
        case .toggleLike(let match):
            viewModel.toggleLike(matchId: match.id)
            
        case .viewDetail(let match):
            matchDetailVM.setState(.success(match))
            router.navigationMatchDetail()
            
        case .analysis(let match):
            //Task { try await aiAnalysisManager.aiCoordinator.aiManager.deleteAPIKey() }
            
            print("AI Analysis Match", match.homeTeam.name ?? "", match.awayTeam.name ?? "")
            aiAnalysisManager.handleAnalysisRequest(for: match)
            
        case .toggleNotify(let match):
            viewModel.toggleNotify(matchId: match.id)
            
        default:
            break
        }
    }
}

// MARK: - Success State View with Competition Tabs

struct MatchesSuccessView<VM: BaseMatchesViewModel>: View {
    @ObservedObject var viewModel: VM
    let matches: [Match]
    var kindMatchView: KindMatchView
    var onTeamEvent: (ItemEvent<Team>) -> Void
    var onMatchEvent: (ItemEvent<Match>) -> Void
    var onConfigureAI: () -> Void
    
    @Environment(\.colorScheme) var colorScheme
    @Namespace var animation
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                // Result Set Info
                if let resultSet = viewModel.resultSet {
                    ResultSetInfoView(resultSet: resultSet)
                }
                
                Spacer(minLength: 0)
                
                // Navigation bar bị ẩn nên nút cấu hình AI đặt trong nội dung, không dùng .toolbar
                if case .FullActions = kindMatchView {
                    AIConfigurationButton(action: onConfigureAI)
                }
            }
            
            // Competition Tabs
            if viewModel.matchesByCompetition.count > 1 {
                CompetitionTabsView(
                    competitions: viewModel.matchesByCompetition,
                    selectedIndex: $viewModel.selectedCompetitionIndex,
                    colorScheme: colorScheme,
                    animation: animation
                )
            }
            
            // Matches List with TabView
            if viewModel.matchesByCompetition.isEmpty {
                EmptyMatchesView()
            } else if viewModel.matchesByCompetition.count == 1 {
                // Single competition - no need for TabView
                MatchesListView(
                    matches: viewModel.selectedMatches,
                    viewModel: viewModel
                    , kindMatchView: kindMatchView,
                    onTeamEvent: onTeamEvent,
                    onMatchEvent: onMatchEvent
                )
            } else {
                // Multiple competitions - use TabView
                TabView(selection: $viewModel.selectedCompetitionIndex) {
                    ForEach(Array(viewModel.matchesByCompetition.enumerated()), id: \.element.id) { index, competition in
                        MatchesListView(
                            matches: competition.matches ?? [],
                            viewModel: viewModel
                            , kindMatchView: kindMatchView,
                            onTeamEvent: onTeamEvent,
                            onMatchEvent: onMatchEvent
                        )
                        .tag(index)
                    }
                }
                .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.2), value: viewModel.selectedCompetitionIndex)
            }
        }
        .padding(5)
    }
}

// MARK: - AI Configuration Button

struct AIConfigurationButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape")
                .frame(width: 44, height: 30)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("AI Configuration")
    }
}

// MARK: - Result Set Info View

struct ResultSetInfoView: View {
    let resultSet: ResultSet
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(resultSet.fromDateToDate)
                .font(.caption2)
            
            HStack(spacing: 15) {
                //StatItem(label: "Played", value: resultSet.played)
                if let wins = resultSet.wins {
                    StatItem(label: "Wins", value: wins)
                }
                if let draws = resultSet.draws {
                    StatItem(label: "Draws", value: draws)
                }
                if let losses = resultSet.losses {
                    StatItem(label: "Losses", value: losses)
                }
            }
        }
        .padding(.vertical, 5)
    }
}

struct StatItem: View {
    let label: String
    let value: Int
    
    var body: some View {
        HStack(spacing: 4) {
            Text(label + ":")
                .font(.caption2)
                .foregroundColor(.secondary)
            Text("\(value)")
                .font(.caption2.bold())
        }
    }
}

// MARK: - Competition Tabs View

struct CompetitionTabsView: View {
    let competitions: [MatchByCompetition]
    @Binding var selectedIndex: Int
    let colorScheme: ColorScheme
    let animation: Namespace.ID
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(competitions.enumerated()), id: \.element.id) { index, competition in
                    CompetitionTabItem(
                        competition: competition.competition,
                        isSelected: selectedIndex == index
                    )
                    .padding(10)
                    .themedBackground(.itemSelected(
                        tintColor: .backgroundColor(for: colorScheme),
                        isSelected: selectedIndex == index,
                        animationID: animation,
                        animationName: "MatchByCompetitionMenu"
                    ))
                    .onTapGesture {
                        withAnimation(.spring()) {
                            selectedIndex = index
                        }
                    }
                }
            }
            .padding(.horizontal, 5)
        }
    }
}

struct CompetitionTabItem: View {
    let competition: Competition
    let isSelected: Bool
    
    var body: some View {
        CompetitionItemView(competition: competition)
    }
}

// MARK: - Matches List View

struct MatchesListView<VM: BaseMatchesViewModel>: View {
    let matches: [Match]
    @ObservedObject var viewModel: VM
    
    var kindMatchView: KindMatchView
    
    var onTeamEvent: (ItemEvent<Team>) -> Void
    var onMatchEvent: (ItemEvent<Match>) -> Void
    
    @State private var showModels: [Bool] = []
    @State private var repeatAnimationOnAppear = true
    
    private let pagination = PaginationConfiguration(pageSize: 10)
    
    /// Danh sách xếp từ đầu mùa nên mở sẵn trang có trận từ hôm nay trở đi.
    /// Lịch sử đối đầu xếp trận mới trước nên mở trang đầu.
    private var isStartMatch: ((Match) -> Bool)? {
        guard case .FullActions = kindMatchView else { return nil }
        let today = Calendar.current.startOfDay(for: .now).ISO8601Format()
        return { $0.utcDate >= today }
    }
    
    var body: some View {
        PaginatedList(
            dataSource: InMemoryDataSource(items: matches)
            , configuration: pagination
            , startAt: isStartMatch) { match in
                Group {
                    switch kindMatchView {
                    case .NoneAction:
                        matchItemNoneActionView(for: match)
                    case .FullActions:
                        matchItemFullActionsView(for: match)
                    }
                }
            }
            .onAppear{
                withAnimation {
                    if showModels.count != matches.count {
                        self.showModels = Array(repeating: false, count: matches.count)
                   }
                }
            }
        
        /*
        ListItemPerPageView(
            listItem: matches,
            hasEffectOnApear: true,
            showModels: $showModels,
            repeatAnimationOnApear: $repeatAnimationOnAppear,
            itemView: { match in
                Group {
                    switch kindMatchView {
                    case .NoneAction:
                        matchItemNoneActionView(for: match)
                    case .FullActions:
                        matchItemFullActionsView(for: match)
                    }
                }
            }
        )
        */
    }
    
    @ViewBuilder
    private func matchItemFullActionsView(for match: Match) -> some View {
        if let index = matches.firstIndex(where: { $0.id == match.id }) {
            UniversalMatchItemView.interactive(
                stateStoreVM: viewModel
                , match: match
                , isVisible: showModels.indices.contains(index) ? $showModels[index] : .constant(false)
                , delay: Double(pagination.positionInPage(of: index)) * 0.03
                , onEventTeam: onTeamEvent
                , onEventMatch: onMatchEvent)
            .onAppear{
                guard showModels.count > 0 else { return }
                guard showModels[index] == false else { return }
                withAnimation {
                    showModels[index] = true
                }
            }
            
        }
    }
    
    @ViewBuilder
    private func matchItemNoneActionView(for match: Match) -> some View {
        if let index = matches.firstIndex(where: { $0.id == match.id }) {
            UniversalMatchItemView.simpleMatch(match: match)
            
        }
    }
}

// MARK: - Match Menu View

struct MatchMenuView: View {
    let match: Match
    var onEventMatch: (ItemEvent<Match>) -> Void
    @Binding var showingTooltipMenu: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            /*
             MenuButton(icon: "book.pages", text: "Previous encounters") {
                 onEventMatch(.previousEncounters(for: match))
             }
            */
            
            MenuButton(icon: "list.bullet.clipboard", text: "View Detail") {
                showingTooltipMenu = false
                onEventMatch(.viewDetail(for: match))
            }
            
            //if match.status != "FINISHED" {
            if match.status != .finished {
                MenuButton(icon: "chart.xyaxis.line", text: "AI analysis") {
                    onEventMatch(.analysis(for: match))
                }
            }
            
            MenuButton(icon: match.notify ? "bell.fill" : "bell", text: "Notification") {
                onEventMatch(.toggleNotify(for: match))
            }
            
            MenuButton(
                icon: match.like ? "heart.fill" : "heart",
                text: "Favorite"
            ) {
                onEventMatch(.toggleLike(for: match))
            }
        }
        .padding(10)
        .presentationBackground(.clear)
        .presentationCompactAdaptation(.popover)
        .themedBackground(.card())
    }
}

struct MenuButton: View {
    let icon: String
    let text: String
    let action: () -> Void
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
        }
        .presentationBackground(.clear)
        .onTapGesture(perform: action)
    }
}

// MARK: - Empty State View

struct EmptyMatchesView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "sportscourt")
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            Text("No matches found")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}


struct ScoreView: View {
    var score: Score
    
    var body: some View {
        VStack {
            Text("\(score.fullTime.home ?? 0) - \(score.fullTime.away ?? 0)")
                
        }
    }
}


struct TeamName: View {
    var name: String
    var kindTeam: KindTeam
    var body: some View {
        Text(name)
            .fontByDevice(.caption, weight: .medium)
            .foregroundStyle(.white)
            .lineLimit(2)
            .paddingByDevice(.small)
            .background {
                ArrowShape()
                    .foregroundStyle(LinearGradient(gradient: Gradient(colors: [.blue, .blue, .blue, .white.opacity(0.1)]), startPoint: .trailing, endPoint: .leading))
                    .rotation3DEffect(Angle(degrees: kindTeam == .HomeTeam ? 0 : 180), axis: (0, 1, 0))
                    .frame(width: UIScreen.main.bounds.width/2 - 50.0)
            }
    }
}

struct TeamBadgeView: View {
    var teamUrl: String
    var body: some View {
        RemoteImageView(urlString: teamUrl, size: 40)
            .offset(y: -25)
    }
}

