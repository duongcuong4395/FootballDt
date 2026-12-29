//
//  MatchAIAnalysis.swift
//  FootballDt
//
//  Created by Macbook on 14/1/26.
//

import SwiftUI
import AIManageKit

protocol MatchAIAnalysis: AnyObject {
    var aiCoordinator: AIAnalysisCoordinator { get }
    var fetchMatchesByHeadToHeadUseCase: FetchMatchesByHeadToHeadUseCase { get }
    // State management
    var showAnalysisView: Bool { get set }
    var selectedMatchForAnalysis: Match? { get set }
    var matchesByHeadToHead: MatchesByHeadToHead? { get set }
    var isLoadingEncounters: Bool { get set }
    var showAIConfigSheet: Bool { get set }
}

extension MatchAIAnalysis {
    func handleAnalysisRequest(for match: Match) {
        Task { @MainActor in
            // Step 1: Check if AI can analyze (with validation)
            let canAnalyze = await aiCoordinator.canAnalyze()
            
            if !canAnalyze {
                // Show config required
                showAIConfigSheet = true
                return
            }
            
            // Step 2: Set selected match
            selectedMatchForAnalysis = match
            
            // Step 3: Load matches By Head To Head
            loadMatchesByHeadToHead(for: match)
        }
    }
    
    private func loadMatchesByHeadToHead(for match: Match) {
        guard match.homeTeam.id != nil,
            match.awayTeam.id != nil else {
          showAnalysisView = true
          return
        }
        
        isLoadingEncounters = true
        
        Task { @MainActor in
            do {
                let headToHead = try await fetchMatchesByHeadToHeadUseCase.execute(by: match.id, and: nil)
                
                debugLog("load matchesByHeadToHead encounters.count: \(headToHead.matches?.count ?? 0)")
                
                matchesByHeadToHead = headToHead
                isLoadingEncounters = false
                showAnalysisView = true
                
            } catch {
                debugLog("Error loading matches By Head To Head: \(error)")
                
                matchesByHeadToHead = nil
                isLoadingEncounters = false
                showAnalysisView = true
            }
        }
    }
    
    var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
            
            VStack(spacing: 20) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)
                
                VStack(spacing: 8) {
                    Text("Loading head-to-head history...")
                        .font(.headline)
                        .foregroundStyle(.white)
                    
                    Text("Please wait...")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }
            .padding(30)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.systemGray6))
            )
        }
    }
}


class MatchAIAnalysisManager: ObservableObject, MatchAIAnalysis {
    let aiCoordinator: AIAnalysisCoordinator
    let fetchMatchesByHeadToHeadUseCase: FetchMatchesByHeadToHeadUseCase
    
    @Published var showAnalysisView = false
    @Published var selectedMatchForAnalysis: Match?
    @Published var matchesByHeadToHead: MatchesByHeadToHead?
    @Published var isLoadingEncounters = false
    @Published var showAIConfigSheet = false
    
    init(
        aiCoordinator: AIAnalysisCoordinator
        , fetchMatchesByHeadToHeadUseCase: FetchMatchesByHeadToHeadUseCase
    ) {
        self.aiCoordinator = aiCoordinator
        self.fetchMatchesByHeadToHeadUseCase = fetchMatchesByHeadToHeadUseCase
    }
}

struct AIConfigurationSheet: View {
    @ObservedObject var coordinator: AIAnalysisCoordinator
    @State private var apiKey = ""
    @State private var showKeyInput = false
    @State private var isValidating = false
    @State private var validationMessage: String?
    @State private var isValidationSuccessful = false
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        // Lưu key, kiểm tra kết nối và tải danh sách model đều gọi Gemini, nên cũng cần đồng ý trước
        if coordinator.hasConsent {
            configurationView
        } else {
            AIConsentView(onAgree: coordinator.grantConsent, onDecline: { dismiss() })
        }
    }
    
    private var configurationView: some View {
        NavigationStack {
            Form {
                // Status Section
                Section {
                    HStack {
                        Image(systemName: statusIcon)
                            .foregroundStyle(statusColor)
                            .accessibilityHidden(true)
                        Text("Status")
                        Spacer()
                        Text(statusText)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    
                    if let message = validationMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(isValidationSuccessful ? .green : .red)
                    }
                } header: {
                    Text("AI Connection")
                }
                
                // API Key Section
                Section {
                    if coordinator.aiManager.keyStatus == .notConfigured || showKeyInput {
                        VStack(alignment: .leading, spacing: 8) {
                            SecureField("Enter Gemini API Key", text: $apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .disabled(isValidating)
                            
                            Button(action: saveAPIKey) {
                                if isValidating {
                                    ProgressView()
                                        .frame(maxWidth: .infinity)
                                } else {
                                    Text("Save API Key")
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .disabled(apiKey.isEmpty || isValidating)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Configured API Key")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .accessibilityHidden(true)
                            }
                            
                            Button("Change API Key") {
                                showKeyInput = true
                            }
                            .foregroundStyle(.blue)
                        }
                    }
                } header: {
                    Text("API Key")
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Get a free API Key from Google AI Studio")
                        
                        Link(destination: URL(string: "https://makersuite.google.com/app/apikey")!) {
                            HStack {
                                Image(systemName: "link")
                                Text("Open Google AI Studio")
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }
                        }
                    }
                }
                
                // Model Selection
                Section {
                    NavigationLink {
                        AIModelPickerView(aiManager: coordinator.aiManager)
                    } label: {
                        HStack {
                            Text("Model AI")
                            Spacer()
                            Text(coordinator.aiManager.configuration.model.displayName)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Model Configuration")
                }
                
                // Test Connection
                if coordinator.aiManager.keyStatus == .valid {
                    Section {
                        Button(action: testConnection) {
                            HStack {
                                Image(systemName: "checkmark.circle")
                                    .accessibilityHidden(true)
                                Text("Check the connection")
                                Spacer()
                                if isValidating {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                }
                            }
                        }
                        .disabled(isValidating)
                    }
                }
                
                Section {
                    Button("Withdraw consent", role: .destructive, action: coordinator.revokeConsent)
                        .disabled(isValidating)
                } footer: {
                    Text("The app stops sending data to Gemini until you agree again. Your API key stays on this device.")
                }
            }
            .navigationTitle("AI Configuration")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            coordinator.restoreSavedModel()
        }
        // AIModelPickerView đổi model thẳng trên aiManager nên lưu theo thay đổi ở đây
        .onChange(of: coordinator.aiManager.configuration.model) { _, model in
            AIModelStore.save(model)
        }
    }
    
    // MARK: - Properties
    
    private var statusIcon: String {
        switch coordinator.aiManager.keyStatus {
        case .valid: return "checkmark.circle.fill"
        case .invalid: return "xmark.circle.fill"
        case .validating: return "clock.fill"
        case .notConfigured: return "exclamationmark.circle.fill"
        }
    }
    
    private var statusColor: Color {
        switch coordinator.aiManager.keyStatus {
        case .valid: return .green
        case .invalid: return .red
        case .validating: return .orange
        case .notConfigured: return .gray
        }
    }
    
    private var statusText: String {
        switch coordinator.aiManager.keyStatus {
        case .valid: return String(localized: "Connected")
        case .invalid: return String(localized: "Invalid")
        case .validating: return String(localized: "Verification in progress...")
        case .notConfigured: return String(localized: "Not yet configured")
        }
    }
    
    // MARK: - Actions
    
    private func saveAPIKey() {
        guard !apiKey.isEmpty else { return }
        
        isValidating = true
        validationMessage = nil
        
        Task {
            do {
                try await coordinator.updateAPIKey(apiKey)
                
                await MainActor.run {
                    isValidating = false
                    isValidationSuccessful = true
                    validationMessage = String(localized: "✓ The API Key has been successfully saved")
                    apiKey = ""
                    showKeyInput = false
                }
                
                // Auto dismiss after success
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                await MainActor.run {
                    validationMessage = nil
                }
                
            } catch {
                await MainActor.run {
                    isValidating = false
                    isValidationSuccessful = false
                    validationMessage = "✗ \(error.aiMessage)"
                }
            }
        }
    }
    
    private func testConnection() {
        isValidating = true
        validationMessage = nil
        
        Task {
            do {
                let response = try await coordinator.aiManager.sendRequest(
                    prompt: "Hello, test connection",
                    configuration: AIConfiguration(
                        maxOutputTokens: 10,
                        timeout: 10,
                        retryAttempts: 1
                    )
                )
                
                await MainActor.run {
                    isValidating = false
                    isValidationSuccessful = true
                    validationMessage = String(localized: "✓ Connection successful: \(String(response.text.prefix(20)))...")
                }
                
            } catch {
                await MainActor.run {
                    isValidating = false
                    isValidationSuccessful = false
                    validationMessage = String(localized: "✗ Connection failed: \(error.aiMessage)")
                }
            }
        }
    }
}
