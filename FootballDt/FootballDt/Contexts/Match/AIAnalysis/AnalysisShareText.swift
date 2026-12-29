//
//  AnalysisShareText.swift
//  FootballDt
//

import Foundation

extension AnalysisResult {
    var shareTitle: String {
        "\(match.homeTeam.displayName) - \(match.awayTeam.displayName)"
    }
    
    /// Bài phân tích dạng chữ thường. Tin nhắn không hiểu markdown nên bỏ các ký hiệu của nó.
    var shareText: String {
        """
        \(shareTitle)
        \(match.competition.name), \(match.eventTime)
        
        \(markdown.withoutMarkdownSymbols)
        
        \(String(localized: "AI-generated content, for reference only."))
        """
    }
}

extension String {
    var withoutMarkdownSymbols: String {
        [
            // Đường kẻ ngang và dòng ngăn đầu bảng
            (#"(?m)^[ \t]*(-{3,}|\|[ \t:|-]+\|)[ \t]*(\n|\z)"#, "")
            // Tiêu đề
            , (#"(?m)^[ \t]*#{1,6}[ \t]+"#, "")
            // Gạch đầu dòng bằng dấu sao, đổi trước khi bỏ chữ đậm
            , (#"(?m)^([ \t]*)\*[ \t]+"#, "$1- ")
            , (#"\*\*"#, "")
            , (#"\n{3,}"#, "\n\n")
        ]
        .reduce(self) { text, rule in
            text.replacingOccurrences(of: rule.0, with: rule.1, options: .regularExpression)
        }
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
