//
//  FootballAPIClient.swift
//  FootballDt
//
//  Created by Macbook on 28/12/26.
//

import Foundation
import Networking

// MARK: - Error

/// Lỗi khi gọi football-data.org, có nội dung hiện được cho người dùng
enum FootballAPIError: LocalizedError {
    /// Server trả lời bằng một thông báo lỗi, ví dụ 403 hoặc 429
    case server(code: Int?, message: String?)
    case network(String)
    /// Server trả lời bằng nội dung không phải JSON, thường là trang lỗi 5xx
    case unavailable
    case invalidData
    
    /// Lỗi có thể tự hết nếu gọi lại sau vài giây.
    /// Lỗi 4xx thì không: gọi lại khi hết lượt (429) chỉ tốn thêm lượt.
    var isTemporary: Bool {
        switch self {
        case .server(let code, _): return (code ?? 0) >= 500
        case .network, .unavailable: return true
        case .invalidData: return false
        }
    }
    
    var errorDescription: String? {
        switch self {
        case .server(let code, let message):
            if let message, !message.isEmpty { return message }
            guard let code else { return String(localized: "The server could not process this request.") }
            return String(localized: "The server could not process this request (error \(code)).")
        case .network(let reason):
            return reason
        case .unavailable:
            return String(localized: "The server is not available right now.")
        case .invalidData:
            return String(localized: "The server returned data the app could not read.")
        }
    }
}

// MARK: - Response

/// Bọc response để nhận ra body báo lỗi.
///
/// DTO có toàn trường optional nên body `{"message": ..., "errorCode": 429}` vẫn decode được thành dữ liệu rỗng.
/// `Networking` không kiểm tra mã HTTP, vì vậy phải kiểm tra body trước khi decode dữ liệu.
struct FootballAPIResponse<Value: Decodable>: Decodable {
    let value: Value
    
    init(from decoder: Decoder) throws {
        if let body = try? ErrorBody(from: decoder), body.isError {
            throw FootballAPIError.server(code: body.code, message: body.message)
        }
        value = try Value(from: decoder)
    }
    
    /// Server dùng `errorCode` cho phần lớn lỗi và `error` cho 404
    private struct ErrorBody: Decodable {
        var message: String?
        var errorCode: Int?
        var error: Int?
        
        var code: Int? { errorCode ?? error }
        var isError: Bool { code != nil || message != nil }
    }
}

// MARK: - Client

protocol FootballAPIClient: APIExecution {
    var cache: FootballResponseCache { get }
}

extension FootballAPIClient {
    var cache: FootballResponseCache { .shared }
    
    /// Lấy dữ liệu từ cache nếu còn hạn, không thì gọi API
    func fetch<Value: Decodable, Router: HttpRouter>(
        _ endpoint: Router
        , cachedAs lifetime: CacheLifetime
    ) async throws -> Value where Router.ResponseType == FootballAPIResponse<Value> {
        let key = cacheKey(for: endpoint)
        if let cached: Value = cache.value(for: key) { return cached }
        
        let value: Value = try await request(endpoint)
        cache.store(value, for: key, lifetime: lifetime)
        return value
    }
    
    private func cacheKey<Router: HttpRouter>(for endpoint: Router) -> String {
        let query = (endpoint.queryParameters ?? [:])
            .map { "\($0.key)=\($0.value)" }
            .sorted()
            .joined(separator: "&")
        return "\(endpoint.path)?\(query)"
    }
    
    private func request<Value: Decodable, Router: HttpRouter>(
        _ endpoint: Router
    ) async throws -> Value where Router.ResponseType == FootballAPIResponse<Value> {
        do {
            return try await sendRequest(for: endpoint).value
        } catch APIError.decodingError(let error) {
            throw apiError(fromDecoding: error)
        } catch APIError.requestError(let error) {
            let reason = error.underlyingError?.localizedDescription ?? error.localizedDescription
            throw FootballAPIError.network(reason)
        }
    }
    
    private func apiError(fromDecoding error: Error) -> FootballAPIError {
        if let error = error as? FootballAPIError { return error }
        
        // Không parse được ngay từ gốc nghĩa là body không phải JSON
        if case DecodingError.dataCorrupted(let context) = error, context.codingPath.isEmpty {
            return .unavailable
        }
        return .invalidData
    }
}

// MARK: - Retry

/// Gọi lại khi gặp lỗi tạm thời (mất mạng, 5xx). Lỗi khác được ném ra ngay.
func retryingTemporaryFailures<Value>(
    maxAttempts: Int = 3
    , initialDelay: TimeInterval = 1
    , operation: () async throws -> Value
) async throws -> Value {
    var delay = initialDelay
    
    for _ in 1..<maxAttempts {
        do {
            return try await operation()
        } catch let error as FootballAPIError where error.isTemporary {
            try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            delay *= 2
        }
    }
    return try await operation()
}
