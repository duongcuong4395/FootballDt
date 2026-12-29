//
//  LocalizationTests.swift
//  FootballDtTests
//

import AIManageKit
import Foundation
import Testing
@testable import FootballDt

@Suite("Bản dịch")
struct LocalizationTests {
    
    /// Bản tiếng Việt đúng như khi đóng gói trong app
    private func vietnamese() throws -> [String: String] {
        let url = try #require(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "vi"))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }
    
    /// Kiểu của các tham số theo thứ tự truyền vào, ví dụ ["lld", "@"]
    private func arguments(of format: String) throws -> [String] {
        let regex = try NSRegularExpression(pattern: #"%(?:(\d+)\$)?(lld|@)"#)
        let text = format as NSString
        return regex.matches(in: format, range: NSRange(location: 0, length: text.length))
            .enumerated()
            .map { index, match in
                let position = match.range(at: 1)
                let order = position.location == NSNotFound ? index + 1 : Int(text.substring(with: position)) ?? 0
                return (order, text.substring(with: match.range(at: 2)))
            }
            .sorted { $0.0 < $1.0 }
            .map(\.1)
    }
    
    @Test("Tham số trong bản dịch khớp với bản gốc, nếu lệch thì app có thể crash")
    func matchingArguments() throws {
        let strings = try vietnamese()
        #expect(strings.count > 100)
        for (key, value) in strings {
            #expect(try arguments(of: key) == arguments(of: value), "\(key) → \(value)")
            #expect(!value.isEmpty, "\(key)")
        }
    }
    
    @Test("Vị trí thi đấu API gửi về có bản dịch, vị trí lạ thì giữ nguyên")
    func positions() throws {
        let strings = try vietnamese()
        for position in ["Goalkeeper", "Defence", "Midfield", "Offence"] {
            #expect(strings[position] != nil)
        }
        #expect("Goalkeeper".localizedPosition == "Goalkeeper")
        #expect("Sweeper 100%".localizedPosition == "Sweeper 100%")
        #expect("".localizedPosition == "")
    }
    
    @Test("Lỗi AI hiện lời nhắn của app, lỗi khác giữ lời nhắn gốc")
    func aiErrors() {
        #expect(AIError.timeout.aiMessage == "Request timeout. Please try again.")
        #expect(AIError.requestFailed("quota").aiMessage == "Request failed: quota")
        #expect(FootballAPIError.unavailable.aiMessage == "The server is not available right now.")
    }
}
