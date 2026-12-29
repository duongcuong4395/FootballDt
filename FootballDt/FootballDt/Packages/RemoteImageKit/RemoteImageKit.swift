//
//  RemoteImageKit.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI
import SDWebImageSwiftUI

/// Ảnh tải từ mạng, dùng cho cả PNG/JPG/WebP và SVG.
/// VoiceOver bỏ qua ảnh, vì tên luôn nằm ngay bên cạnh; nơi chỉ có ảnh thì tự đặt nhãn.
/// SDWebImage tự nhận định dạng từ dữ liệu; SVG cần `SDImageSVGCoder` đăng ký trong `FootballDtApp`.
struct RemoteImageView: View {

    let urlString: String?
    let size: CGFloat
    
    /// Biểu tượng hiện khi không có URL hợp lệ hoặc tải lỗi
    var fallbackSystemImage: String = "photo"
    
    var body: some View {
        content
            .accessibilityHidden(true)
    }
    
    @ViewBuilder
    private var content: some View {
        if let urlString {
            WebImage(url: URL(string: urlString)) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFit()
                case .failure:
                    fallback
                case .empty:
                    if URL(string: urlString) == nil {
                        fallback
                    } else {
                        ProgressView()
                    }
                }
            }
            .frame(width: size, height: size)
        }
        else {
            Text("Not Found")
        }
    }
    
    private var fallback: some View {
        Image(systemName: fallbackSystemImage)
            .resizable()
            .scaledToFit()
            .foregroundColor(.gray)
    }
}
