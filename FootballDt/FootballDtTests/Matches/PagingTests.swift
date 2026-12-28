//
//  PagingTests.swift
//  FootballDtTests
//

import Foundation
import Testing
@testable import FootballDt

@MainActor
@Suite("Phân trang")
struct PagingTests {
    
    private struct Item: Identifiable {
        let id: Int
    }
    
    private func pages(of count: Int, startAt: ((Item) -> Bool)? = nil) -> PaginationViewModel<InMemoryDataSource<Item>> {
        PaginationViewModel(
            dataSource: InMemoryDataSource(items: (0..<count).map(Item.init))
            , configuration: PaginationConfiguration(pageSize: 10)
            , startAt: startAt
        )
    }
    
    @Test("Có dữ liệu ngay khi tạo, trang cuối có thể thiếu")
    func navigation() {
        let model = pages(of: 25)
        #expect(model.items.map(\.id) == Array(0..<10))
        #expect(model.state.pageRange == "1 / 3")
        #expect(!model.state.hasPrevious)
        
        model.goToPage(99)
        #expect(model.items.map(\.id) == Array(20..<25))
        #expect(!model.state.hasNext)
        
        model.nextPage()
        #expect(model.state.currentPage == 3)
        model.previousPage()
        #expect(model.state.currentPage == 2)
    }
    
    @Test("Mở ở trang có trận cần xem, không có thì ở trang cuối")
    func startPage() {
        #expect(pages(of: 380, startAt: { $0.id >= 165 }).state.currentPage == 17)
        #expect(pages(of: 25, startAt: { _ in false }).state.currentPage == 3)
    }
    
    @Test("Danh sách rỗng")
    func empty() {
        let model = pages(of: 0, startAt: { _ in true })
        #expect(model.items.isEmpty)
        #expect(model.state.pageRange == "1 / 1")
    }
    
    @Test("Vị trí trong trang, dùng cho độ trễ hiệu ứng")
    func positionInPage() {
        #expect(PaginationConfiguration(pageSize: 10).positionInPage(of: 165) == 5)
    }
}
