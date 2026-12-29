//
//  AnalysisShareTextTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@Suite("Chữ để chia sẻ bài phân tích")
struct AnalysisShareTextTests {
    
    @Test("Bỏ ký hiệu markdown, giữ nguyên nội dung")
    func plainText() {
        let markdown = """
        ### 3. 🎲 Dự Đoán
        - **Tỷ số dự đoán:** 2-1
        * **Độ tin cậy:** Cao
        
        ---
        
        | Đội | Thắng |
        |-----|:-----:|
        | Arsenal | 4 |
        """
        #expect(markdown.withoutMarkdownSymbols == """
        3. 🎲 Dự Đoán
        - Tỷ số dự đoán: 2-1
        - Độ tin cậy: Cao
        
        | Đội | Thắng |
        | Arsenal | 4 |
        """)
    }
    
    @Test("Có tên trận, giải, bài viết và lời nhắc do AI tạo")
    func wholeText() {
        let match = Samples.match(1)
        let result = AnalysisResult(
            match: match, markdown: "**Hòa**", analyzedAt: .now, prediction: nil, confidence: .medium
        )
        #expect(result.shareText == """
        Arsenal - Chelsea
        \(match.competition.name), \(match.eventTime)
        
        Hòa
        
        AI-generated content, for reference only.
        """)
    }
}
