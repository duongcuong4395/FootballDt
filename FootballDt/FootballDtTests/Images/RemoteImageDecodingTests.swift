//
//  RemoteImageDecodingTests.swift
//  FootballDtTests
//

import Testing
import UIKit
import SDWebImage
@testable import FootballDt

/// Logo đội và giải có cả PNG lẫn SVG, và mọi ảnh đi qua SDWebImage.
/// Test chạy bên trong app, nên dùng đúng các coder mà `FootballDtApp` đã đăng ký.
@Suite("Đọc ảnh từ mạng")
struct RemoteImageDecodingTests {
    
    @Test("Đọc được logo SVG")
    func decodesSVG() throws {
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" width="40" height="20"><rect width="40" height="20" fill="#d00"/></svg>
        """
        let image = try #require(UIImage.sd_image(with: Data(svg.utf8)))
        #expect(image.size == CGSize(width: 40, height: 20))
    }
    
    @Test("Đọc được logo PNG")
    func decodesPNG() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let png = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 20), format: format).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        }
        let image = try #require(UIImage.sd_image(with: png))
        #expect(image.size == CGSize(width: 40, height: 20))
    }
}
