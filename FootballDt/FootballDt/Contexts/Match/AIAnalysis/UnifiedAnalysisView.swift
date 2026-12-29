//
//  UnifiedAnalysisView.swift
//  FootballDt
//
//  Created by Macbook on 13/1/26.
//

import SwiftUI
import MarkdownTypingKit

/// View with complete integration of AIManageKit + MarkdownTypingKit
struct UnifiedAnalysisView: View {
    let match: Match
    let matchesByHeadToHead: MatchesByHeadToHead?
    
    @StateObject private var coordinator: AIAnalysisCoordinator
    @State private var showAIConfigSheet = false
    @Environment(\.dismiss) var dismiss
    
    init(match: Match, matchesByHeadToHead: MatchesByHeadToHead?, coordinator: AIAnalysisCoordinator) {
        self.match = match
        self.matchesByHeadToHead = matchesByHeadToHead
        _coordinator = StateObject(wrappedValue: coordinator)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                // Content based on state
                contentView
            }
            .navigationTitle("AI Analytics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .topBarLeading) {
                    if case .analyzing = coordinator.state {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }
            }
        }
        .sheet(isPresented: $showAIConfigSheet, onDismiss: startAnalysis) {
            AIConfigurationSheet(coordinator: coordinator)
        }
        .onAppear {
            startAnalysis()
        }
        .onDisappear {
            coordinator.cancelAnalysis()
        }
    }
    
    // MARK: - Content View
    
    @ViewBuilder
    private var contentView: some View {
        switch coordinator.state {
        case .idle, .checkingConfiguration:
            checkingView
            
        case .consentRequired:
            AIConsentView(
                onAgree: {
                    coordinator.grantConsent()
                    startAnalysis()
                }
                , onDecline: { dismiss() }
            )
            
        case .configurationRequired(let reason):
            configurationRequiredView(reason: reason)
            
        case .ready, .preparingAnalysis:
            preparingView
            
        case .analyzing(let progress):
            analyzingView(progress: progress)
            
        case .completed(let result):
            completedView(result: result)
            
        case .error(let error):
            errorView(error: error)
        }
    }
    
    // MARK: - Checking View
    
    private var checkingView: some View {
        VStack(spacing: 24) {
            ProgressView()
                .scaleEffect(1.5)
            
            VStack(spacing: 8) {
                Text("Checking the configuration...")
                    .font(.headline)
                
                Text("Authenticate API Key and establish connection")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Configuration Required View
    
    private func configurationRequiredView(reason: String) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                    .padding(.top, 40)
                
                // Title
                Text("Required AI Configuration")
                    .font(.title2)
                    .fontWeight(.bold)
                
                // Reason
                Text(reason)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                
                // Configuration Card
                VStack(alignment: .leading, spacing: 16) {
                    Label("Configuration guide", systemImage: "info.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.blue)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        configStep(number: 1, text: "Access Google AI Studio")
                        configStep(number: 2, text: "Generate a free API Key")
                        configStep(number: 3, text: "Copy and paste into the application")
                    }
                    
                    Link(destination: URL(string: "https://makersuite.google.com/app/apikey")!) {
                        HStack {
                            Image(systemName: "link")
                            Text("Open Google AI Studio")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .foregroundStyle(.blue)
                        .cornerRadius(10)
                    }
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
                .padding(.horizontal)
                
                // Action Buttons
                VStack(spacing: 12) {
                    Button(action: {
                        // Navigate to settings
                        showConfigurationSheet()
                    }) {
                        HStack {
                            Image(systemName: "gearshape.fill")
                            Text("Configure Now")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundStyle(.white)
                        .cornerRadius(10)
                    }
                    
                    Button(action: {
                        startAnalysis()
                    }) {
                        HStack {
                            Image(systemName: "arrow.clockwise")
                            Text("Check Again")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundStyle(.blue)
                        .cornerRadius(10)
                    }
                }
                .padding(.horizontal)
                
                Spacer()
            }
        }
    }
    
    private func configStep(number: Int, text: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Color.blue)
                .clipShape(Circle())
            
            Text(text)
                .font(.subheadline)
            
            Spacer()
        }
        .accessibilityElement(children: .combine)
    }
    
    // MARK: - Preparing View
    
    private var preparingView: some View {
        VStack(spacing: 24) {
            ProgressView()
                .scaleEffect(1.5)
            
            VStack(spacing: 8) {
                Text("In progress, analysis is being prepared...")
                    .font(.headline)
                
                Text("Collect data and build a prompt")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Analyzing View (với Streaming + Markdown Typing)
    
    private func analyzingView(progress: Double) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Match Info Card
                matchInfoCard
                
                // Progress Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "brain.head.profile")
                            .foregroundStyle(.blue)
                            .accessibilityHidden(true)
                        Text("AI is Analyzing")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text("\(Int(progress * 100))%")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(.blue)
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
                
                // Streaming Markdown Display with MarkdownTypingKit
                if !coordinator.streamedMarkdown.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "doc.text.fill")
                                .foregroundStyle(.green)
                                .accessibilityHidden(true)
                            Text("Analysis Results")
                                .font(.headline)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            if !coordinator.isStreamComplete {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .accessibilityHidden(true)
                            } else {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .accessibilityLabel("Done")
                                    .accessibilityRemoveTraits(.isSelected)
                            }
                        }
                        
                        // MarkdownTypewriterView from MarkdownTypingKit
                        MarkdownTypewriterView(
                            text: Binding(
                                get: { coordinator.streamedMarkdown },
                                set: { _ in }
                            ),
                            isTypingComplete: Binding(
                                get: { coordinator.isStreamComplete },
                                set: { _ in }
                            ),
                            configuration: MarkdownConfiguration(
                                typingSpeed: .veryFast,
                                showIndicators: false,
                                enableAutoScroll: true,
                                theme: MarkdownTheme(
                                    h1FontSize: 20,
                                    h2FontSize: 18,
                                    h3FontSize: 16,
                                    bodyFontSize: 15,
                                    codeFontSize: 13,
                                    lineSpacing: 3,
                                    sectionSpacing: 8,
                                    primaryColor: .primary,
                                    secondaryColor: .secondary,
                                    codeBackgroundColor: Color(.secondarySystemGroupedBackground),
                                    linkColor: .blue
                                )
                            )
                        )
                        .frame(minHeight: 200)
                    }
                    .padding()
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(12)
                }
            }
            .padding()
        }
    }
    
    // MARK: - Completed View
    
    private func completedView(result: AnalysisResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Match Info
                matchInfoCard
                
                // Quick Prediction Card (if available)
                if let prediction = result.prediction {
                    predictionCard(prediction: prediction, confidence: result.confidence)
                }
                
                // Full Analysis with Markdown
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "doc.richtext.fill")
                            .foregroundStyle(.blue)
                            .accessibilityHidden(true)
                        Text("Detailed Analysis")
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Text(formatDate(result.analyzedAt))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    // Display completed markdown (no typing effect)
                    MarkdownTypewriterView(
                        text: .constant(result.markdown),
                        isTypingComplete: .constant(true),
                        configuration: MarkdownConfiguration(
                            showIndicators: false,
                            enableAutoScroll: false,
                            enableTyping: false,
                            theme: .default
                        )
                    )
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))
                .cornerRadius(12)
                
                // Action Buttons
                HStack(spacing: 12) {
                    // Thêm `preview` thì bảng chia sẻ của iOS mất nút Copy
                    ShareLink(item: result.shareText, subject: Text(result.shareTitle)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.secondarySystemGroupedBackground))
                            .foregroundStyle(.blue)
                            .cornerRadius(10)
                    }
                    
                    Button(action: startAnalysis) {
                        Label("Re-analyze", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundStyle(.white)
                            .cornerRadius(10)
                    }
                }
            }
            .padding()
        }
    }
    
    // MARK: - Error View
    
    private func errorView(error: AIAnalysisError) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.octagon.fill")
                .font(.system(size: 60))
                .foregroundStyle(.red)
                .accessibilityHidden(true)
            
            VStack(spacing: 8) {
                Text("Analysis Failed")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text(error.localizedDescription)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            VStack(spacing: 12) {
                Button(action: startAnalysis) {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                        Text("Retry")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundStyle(.white)
                    .cornerRadius(10)
                }
                
                if error.canFixInConfiguration {
                    Button(action: showConfigurationSheet) {
                        HStack {
                            Image(systemName: "gearshape")
                            Text("Configuration")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.secondarySystemGroupedBackground))
                        .foregroundStyle(.blue)
                        .cornerRadius(10)
                    }
                }
            }
            .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Components
    
    private var matchInfoCard: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(match.competition.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(match.eventTime)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(match.status.displayName)
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(statusColor(match.status.rawValue))
                    .foregroundStyle(.white)
                    .cornerRadius(6)
            }
            
            Divider()
            
            // Teams
            HStack(spacing: 20) {
                // Home Team
                VStack(spacing: 8) {
                    RemoteImageView(
                        urlString: match.homeTeam.crest ?? "",
                        size: 50,
                        fallbackSystemImage: "shield.fill"
                    )
                    
                    Text(match.homeTeam.name ?? "")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity)
                
                // VS
                VStack(spacing: 4) {
                    Text("VS")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundStyle(.secondary)
                    
                    if let matchday = match.matchday {
                        Text("Round \(matchday)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                
                // Away Team
                VStack(spacing: 8) {
                    RemoteImageView(
                        urlString: match.awayTeam.crest ?? "",
                        size: 50,
                        fallbackSystemImage: "shield.fill"
                    )
                    
                    Text(match.awayTeam.name ?? "")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .accessibilityElement(children: .combine)
    }
    
    private func predictionCard(prediction: MatchPrediction, confidence: ConfidenceLevel) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .accessibilityHidden(true)
                Text("Forecast")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            
            HStack(spacing: 16) {
                Text(prediction.outcome.emoji)
                    .font(.system(size: 50))
                    .accessibilityHidden(true)
                
                VStack(alignment: .leading, spacing: 6) {
                    Text(prediction.outcome.title)
                        .font(.title3)
                        .fontWeight(.bold)
                    
                    if let score = prediction.predictedScore {
                        Text("\(score.home) - \(score.away)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(.blue)
                            .accessibilityLabel("Predicted score \(score.home) to \(score.away)")
                    }
                    
                    HStack(spacing: 4) {
                        Text(confidence.emoji)
                            .accessibilityHidden(true)
                        Text("Reliability: \(confidence.title)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
            }
        }
        .padding()
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(12)
    }
    
    // MARK: - Actions
    
    private func startAnalysis() {
        coordinator.startAnalysis(match, matchesByHeadToHead: matchesByHeadToHead)
    }
    
    private func showConfigurationSheet() {
        showAIConfigSheet = true
    }
    
    // MARK: - Helpers
    
    private func statusColor(_ status: String) -> Color {
        switch status {
        case "SCHEDULED", "TIMED": return .blue
        case "IN_PLAY", "EXTRA_TIME", "PENALTY_SHOOTOUT": return .green
        case "FINISHED": return .gray
        default: return .orange
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
