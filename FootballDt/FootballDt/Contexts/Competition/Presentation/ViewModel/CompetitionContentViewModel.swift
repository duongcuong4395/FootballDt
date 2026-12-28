//
//  CompetitionContentViewModel.swift
//  FootballDt
//
//  ViewModel dùng chung cho các tab chỉ tải một nội dung theo mã giải:
//  xếp hạng, đội và ghi bàn
//

import SwiftUI
import StateManagementKit

@MainActor
class CompetitionContentViewModel<Content>: ObservableObject {
    @Published private(set) var state: AsyncState<Content> = .idle
    
    private let fetch: (_ competitionCode: String) async throws -> Content
    
    /// Id của request mới nhất. Kết quả mang id cũ sẽ bị bỏ qua.
    private var currentRequestID = UUID()
    
    init(fetch: @escaping (_ competitionCode: String) async throws -> Content) {
        self.fetch = fetch
    }
    
    func load(competitionCode: String) async {
        let requestID = UUID()
        currentRequestID = requestID
        // Không giữ dữ liệu trước đó, vì nó có thể là của giải khác
        state = .loading(previous: nil)
        
        do {
            let content = try await fetch(competitionCode)
            guard requestID == currentRequestID else { return }
            state = .success(content)
        } catch {
            guard requestID == currentRequestID else { return }
            state = .failure(.unknown(error.localizedDescription))
        }
    }
    
    func reset() {
        currentRequestID = UUID()
        state = .idle
    }
}
