//
//  MatchForecastParser.swift
//  FootballDt
//

import Foundation

/// Đọc kết quả và tỷ số dự đoán từ bài phân tích của AI.
///
/// Hiểu cả bài tiếng Việt và tiếng Anh. Chỉ đọc các dòng có nhãn dự đoán. Không thấy thì trả về nil, không suy ra từ chữ ở chỗ khác trong bài.
struct MatchForecastParser {
    
    // Tên đội trong dòng được thay bằng hai ký hiệu này, để số trong tên (ví dụ "Schalke 04") không bị đọc là bàn thắng
    private static let home = "\u{E000}"
    private static let away = "\u{E001}"
    
    private static let score = #"(?<![\d/.\-])(\d{1,2})\s*[-–—]\s*(\d{1,2})(?![\d/]|-\d)"#
    
    /// Đứng một mình ở đầu dòng: "Kết quả:", "Dự đoán", "Result:", "Prediction"
    private static let resultLabel = #"^[^\p{L}]*(?:kết\s*quả(?:\s*dự\s*đoán)?|dự\s*đoán(?:\s*kết\s*quả)?|(?:predicted\s*)?(?:result|outcome)|prediction|forecast)(?=\s*(?:[:|]|$))"#
    
    /// Chữ "thắng" không bị phủ định
    private static let win = #"(?<!không |not |n't |n’t |fail to |fails to )(?:thắng|(?<!\p{L})(?:wins?|winners?|victory|beats?|defeats?)(?!\p{L}))"#
    
    private static let scoreLabels = [
        #"(?:t[ỷỉ]\s*số\s*dự\s*đoán|dự\s*đoán\s*t[ỷỉ]\s*số|predicted\s*score(?:line)?|score(?:line)?\s*prediction)"#,
        #"^[^\p{L}]*(?:t[ỷỉ]\s*số(?:\s*chính\s*xác)?|(?:final\s*|correct\s*|exact\s*)?score(?:line)?)(?=\s*[:|])"#,
        resultLabel
    ]
    
    private static let outcomeLabels = [
        resultLabel
    ]
    
    private let teamNames: [(pattern: String, token: String)]
    
    /// - Parameters:
    ///   - homeNames: các tên của đội nhà, ví dụ tên đầy đủ, tên ngắn
    ///   - awayNames: các tên của đội khách
    init(homeNames: [String], awayNames: [String]) {
        let homeAliases = Self.aliases(for: homeNames)
        let awayAliases = Self.aliases(for: awayNames)
        
        // Tên trùng ở cả hai đội (ví dụ "Manchester") không phân biệt được nên bỏ
        let names = homeAliases.subtracting(awayAliases).union(["đội nhà", "chủ nhà", "home team", "home"]).map { ($0, Self.home) }
            + awayAliases.subtracting(homeAliases).union(["đội khách", "away team", "away"]).map { ($0, Self.away) }
        
        // Thay tên dài trước, để "Arsenal FC" không còn sót "FC"
        teamNames = names
            .sorted { $0.0.count > $1.0.count }
            .map { name, token in
                (#"(?<![\p{L}\d])"# + NSRegularExpression.escapedPattern(for: name) + #"(?![\p{L}\d])"#, token)
            }
    }
    
    func prediction(from markdown: String) -> MatchPrediction? {
        let lines = predictionLines(in: markdown)
        
        let statedOutcome = Self.outcomeLabels.lazy
            .flatMap { values(for: $0, in: lines) }
            .compactMap(outcome)
            .first
        
        let score = Self.scoreLabels.lazy
            .flatMap { values(for: $0, in: lines) }
            .compactMap(self.score)
            .first
        
        guard let score else {
            return statedOutcome.map { MatchPrediction(outcome: $0, predictedScore: nil) }
        }
        
        let scoreOutcome: MatchOutcome = score.home > score.away ? .homeWin
            : score.home < score.away ? .awayWin
            : .draw
        
        // Tỷ số trái với kết quả đã ghi thì không biết số nào của đội nào, chỉ giữ kết quả
        if let statedOutcome, statedOutcome != scoreOutcome {
            return MatchPrediction(outcome: statedOutcome, predictedScore: nil)
        }
        return MatchPrediction(outcome: scoreOutcome, predictedScore: score)
    }
    
    // MARK: - Lines
    
    /// Các dòng trong mục "Dự đoán", hoặc cả bài nếu không có mục này
    private func predictionLines(in markdown: String) -> [String] {
        let lines = markdown
            .precomposedStringWithCanonicalMapping
            .components(separatedBy: .newlines)
        
        return predictionSection(of: lines)
            .map { $0.replacingOccurrences(of: #"[*_`#\[\]]"#, with: "", options: .regularExpression) }
            .map(replacingTeamNames)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    
    private func predictionSection(of lines: [String]) -> ArraySlice<String> {
        func headingLevel(_ line: String) -> Int? {
            let level = line.trimmingCharacters(in: .whitespaces).prefix { $0 == "#" }.count
            return level > 0 ? level : nil
        }
        func contains(_ pattern: String, _ line: String) -> Bool {
            line.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
        
        // Tiêu đề kiểu "Phân tích và dự đoán trận..." là tên cả bài, không phải mục dự đoán
        guard let start = lines.firstIndex(where: {
            headingLevel($0) != nil && contains(#"dự\s*đoán|predict|forecast"#, $0) && !contains(#"phân\s*tích|analysis"#, $0)
        }), let level = headingLevel(lines[start]) else {
            return lines[...]
        }
        
        // Dừng ở mục kế tiếp, vì mục "Kịch bản thay thế" có thể ghi một tỷ số khác
        let end = lines[(start + 1)...].firstIndex {
            guard let next = headingLevel($0) else { return false }
            return next <= level && !contains(#"dự\s*đoán|kết\s*quả|t[ỷỉ]\s*số|predict|forecast|result|outcome|score"#, $0)
        } ?? lines.endIndex
        return lines[start..<end]
    }
    
    private func replacingTeamNames(in line: String) -> String {
        teamNames.reduce(line) { result, name in
            result.replacingOccurrences(
                of: name.pattern,
                with: name.token,
                options: [.regularExpression, .caseInsensitive]
            )
        }
    }
    
    /// Phần sau nhãn ở mỗi dòng có nhãn. Nhãn đứng một mình thì lấy dòng kế tiếp.
    private func values(for label: String, in lines: [String]) -> [String] {
        lines.indices.compactMap { index in
            let line = lines[index]
            guard let range = line.range(of: label, options: [.regularExpression, .caseInsensitive]) else {
                return nil
            }
            let value = String(line[range.upperBound...])
            if value.rangeOfCharacter(from: .alphanumerics.union(.init(charactersIn: Self.home + Self.away))) != nil {
                return value
            }
            return index + 1 < lines.count ? lines[index + 1] : nil
        }
    }
    
    // MARK: - Values
    
    private func score(in value: String) -> (home: Int, away: Int)? {
        let (h, a) = (Self.home, Self.away)
        
        // "Đội khách 1 - 2 Đội nhà"
        if let score = numbers(matching: "\(a)[^\(h)\(a)\\d]*" + Self.score + "[^\(h)\(a)\\d]*\(h)", in: value) {
            return (home: score.1, away: score.0)
        }
        // "Đội khách thắng 2 - 1": số lớn là của đội thắng
        if let score = numbers(matching: "\(a)[^\(h)\(a)\\d]*\(Self.win)[^\(h)\\d]*" + Self.score, in: value) {
            return (home: min(score.0, score.1), away: max(score.0, score.1))
        }
        // "Đội nhà 2 - Đội khách 1"
        if let score = numbers(matching: "\(h)[\\s:(]*(\\d{1,2})[^\(h)\(a)\\d]*\(a)[\\s:(]*(\\d{1,2})(?!\\d)", in: value) {
            return (home: score.0, away: score.1)
        }
        if let score = numbers(matching: "\(a)[\\s:(]*(\\d{1,2})[^\(h)\(a)\\d]*\(h)[\\s:(]*(\\d{1,2})(?!\\d)", in: value) {
            return (home: score.1, away: score.0)
        }
        // "2 - 1", "Đội nhà 2 - 1 Đội khách"
        return numbers(matching: Self.score, in: value).map { (home: $0.0, away: $0.1) }
    }
    
    private func outcome(in value: String) -> MatchOutcome? {
        let (h, a) = (Self.home, Self.away)
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        
        func position(_ pattern: String) -> String.Index? {
            value.range(of: pattern, options: options)?.lowerBound
        }
        
        let homeWin = position("\(h)[^\(h)\(a)]*\(Self.win)")
        let awayWin = position("\(a)[^\(h)\(a)]*\(Self.win)")
        let draw = position(#"(?<!\p{L})(?:hòa|hoà|draws?|tie)(?!\p{L})"#)
        
        switch (homeWin, awayWin, draw) {
        case (.some, .some, _):
            return nil
        case (let win?, nil, let draw):
            return draw.map { $0 < win } == true ? .draw : .homeWin
        case (nil, let win?, let draw):
            return draw.map { $0 < win } == true ? .draw : .awayWin
        case (nil, nil, .some):
            return .draw
        case (nil, nil, nil):
            // "Chiến thắng thuộc về Đội nhà"
            if position("\(Self.win)[^\(h)\(a)]*\(h)") != nil { return .homeWin }
            if position("\(Self.win)[^\(h)\(a)]*\(a)") != nil { return .awayWin }
            return nil
        }
    }
    
    private func numbers(matching pattern: String, in value: String) -> (Int, Int)? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
              let first = Range(match.range(at: 1), in: value).flatMap({ Int(value[$0]) }),
              let second = Range(match.range(at: 2), in: value).flatMap({ Int(value[$0]) }) else {
            return nil
        }
        return (first, second)
    }
    
    // MARK: - Team Names
    
    /// Thêm tên không có hậu tố câu lạc bộ và từ đầu của tên, vì AI hay viết "Brighton" thay cho "Brighton & Hove Albion FC"
    private static func aliases(for names: [String]) -> Set<String> {
        var result: Set<String> = []
        for name in names {
            let name = name.precomposedStringWithCanonicalMapping.lowercased()
                .trimmingCharacters(in: .whitespaces)
            guard name.count >= 3 else { continue }
            result.insert(name)
            
            let words = name.split(separator: " ").map(String.init)
            let clubWords: Set<String> = ["fc", "afc", "cf", "ac", "as", "sc", "ssc", "cd", "ud", "rc", "sv", "vfb", "vfl", "tsg"]
            let mainWords = words.filter { !clubWords.contains($0) }
            if !mainWords.isEmpty {
                result.insert(mainWords.joined(separator: " "))
            }
            if let first = mainWords.first, first.count >= 4 {
                result.insert(first)
            }
        }
        return result
    }
}
