//
//  BaseMatchesViewModel.swift
//  FootballDt
//
//  Created by Macbook on 6/1/26.
//
//  Shared base class for managing matches grouped by competition
//

import SwiftUI
import StateManagementKit

// MARK: - Protocol định nghĩa data source

protocol MatchesDataSource {
    func fetchMatches() async throws -> Matches
}

// MARK: - Base ViewModel quản lý matches với StateStore

@MainActor
class BaseMatchesViewModel: StateStore<Match> {
    
    
    // MARK: - Published Properties
    @Published var resultSet: ResultSet?
    @Published var aggregates: Aggregates?
    @Published var matchesByCompetition: [MatchByCompetition] = []
    @Published var selectedCompetitionIndex: Int = 0
    
    @Published var matchSelected: Match?
    
    // MARK: - Private Properties
    private var allMatches: [Match] = []
    
    /// Id của lần tải mới nhất. Kết quả mang id cũ sẽ bị bỏ qua.
    private var currentLoadID = UUID()
    
    // MARK: - Computed Properties
    
    var selectedMatches: [Match] {
        guard matchesByCompetition.indices.contains(selectedCompetitionIndex) else {
            return []
        }
        return matchesByCompetition[selectedCompetitionIndex].matches ?? []
    }
    
    // MARK: - Public Methods
    
    /// Load matches từ data source và group theo competition
    ///
    /// Không dùng `loadPage` của `StateStore`: hàm đó vẫn ghi state sau khi reset hoặc bị hủy,
    /// nên dữ liệu của giải cũ có thể hiện ở giải mới.
    func loadMatchesGrouped(dataSource: MatchesDataSource) async {
        let loadID = UUID()
        currentLoadID = loadID
        setState(.loading(previous: nil))
        
        do {
            let data = try await retryingTemporaryFailures {
                // Đã sang giải hay đội khác thì không gọi lại nữa
                guard loadID == currentLoadID else { throw CancellationError() }
                return try await dataSource.fetchMatches()
            }
            guard loadID == currentLoadID else { return }
            
            print("✅ Fetched \(data.matches.count) matches")
            print("📊 Competitions: \(data.matchesByCompetition.count)")
            
            // Update metadata
            resultSet = data.resultSet
            aggregates = data.aggregates
            matchesByCompetition = data.matchesByCompetition
            if !matchesByCompetition.indices.contains(selectedCompetitionIndex) {
                selectedCompetitionIndex = 0
            }
            setState(.success(data.matches))
            print("🎯 State updated")
        } catch {
            guard loadID == currentLoadID else { return }
            setState(.failure(.unknown(error.localizedDescription), previous: nil))
        }
    }
    
    /// Toggle like cho match
    func toggleLike(matchId: Int) {
        guard let match = model(withId: matchId) else { return }
        
        //Update CoreData/SwiftData
        
        // update UI
        update(matchId, keyPath: \.like, value: !match.like)
    }
    
    
    
    
    func toggleNotify(matchId: Int) {
        guard let match = model(withId: matchId) else { return }
        
        //Update CoreData/SwiftData
        
        // update UI
        update(matchId, keyPath: \.notify, value: !match.notify)
    }
    
    func selectMatch(_ match: Match) {
        self.matchSelected = match
    }
    
    /// Select competition by index
    func selectCompetition(at index: Int) {
        guard matchesByCompetition.indices.contains(index) else { return }
        selectedCompetitionIndex = index
    }
    
    /// Reset về trạng thái ban đầu
    func reset() {
        currentLoadID = UUID()
        setState(.idle)
        resultSet = nil
        matchesByCompetition = []
        selectedCompetitionIndex = 0
        matchSelected = nil
    }
}

