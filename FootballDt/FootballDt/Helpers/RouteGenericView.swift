//
//  RouteGenericView.swift
//  FootballDt
//
//  Created by Macbook on 24/12/25.
//

import SwiftUI

struct RouteGenericView<HeaderView: View, ContentView: View>: View {
    
    private var headerView: HeaderView
    private var contentView: ContentView
    
    private var backgroundURLLink: String?
    
    init(
        headerView: HeaderView
        , contentView: ContentView
        , backgroundURLLink: String? = nil
    ) {
            
        self.headerView = headerView
        self.contentView = contentView
        self.backgroundURLLink = backgroundURLLink
    }
    
    var body: some View {
        if let backgroundURLLink {
            VStack {
                headerView
                contentView
                    .padding(.horizontal, 5)
            }
            .padding(.bottom, 0)
            .background{
                RemoteImageView(urlString: backgroundURLLink, size: 100)
            }
            
        } else {
            VStack {
                headerView
                contentView
                    .padding(.horizontal, 5)
            }
            .padding(.bottom, 0)
        }
    }
}


protocol RouteMenu: CaseIterable, Hashable {
    var title: String { get }
    var icon: String { get }
    var color: Color { get }
    @ViewBuilder
    func getIconView() -> AnyView
    @ViewBuilder
    func getIconView(active: Bool) -> AnyView
    @ViewBuilder
    func getView() -> AnyView
}

extension RouteMenu {
    @ViewBuilder
    func getView() -> AnyView {
        AnyView(EmptyView())
    }
}

struct MenuRouteView<T: RouteMenu & RawRepresentable>: View where T.RawValue == String {
    
    @Binding var menu: T
    @Environment(\.colorScheme) var colorScheme
    @Namespace var animation
    
    let animationName: String
    
    
    var body: some View {
        HStack(spacing: 20) {
            ForEach(Array(T.allCases), id: \.self) { item in
                MenuTabIndicatorView(
                    menu: item,
                    isSelected: menu == item
                )
                .themedBackground(.itemSelected(
                    tintColor: .backgroundColor(for: colorScheme),
                    isSelected: menu == item,
                    animationID: animation,
                    animationName: animationName
                ))
                .contentShape(Rectangle())
                .asButton {
                    withAnimation {
                        menu = item
                    }
                }
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(menu == item ? .isSelected : [])
                .id(item)
            }
        }
        .padding(5)
        .padding(.horizontal, 5)
        .themedBackground(.card(tintColor: .backgroundColor(for: colorScheme), material: .none))
        .padding(.horizontal, 5)
    }
}

struct TabViewByMenuRouteView<T: RouteMenu & RawRepresentable>: View where T.RawValue == String {
    
    @Binding var menu: T
    /// Các tab đã mở. `TabView` dựng cả tab ở giữa khi nhảy tab, nên tab chưa mở để trống
    /// để không tải dữ liệu mà người dùng không xem.
    @State private var loadedTabs: Set<T> = []
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        TabView (selection: $menu) {
            ForEach(Array(T.allCases), id: \.self) { item in
                // Khung tab phải cố định: đổi cả view giữa lúc vuốt làm TabView nhảy sai trang.
                ZStack {
                    Color.clear
                    if item == menu || loadedTabs.contains(item) {
                        item.getView()
                    }
                }
                .tag(item)
            }
        }
        .onChange(of: menu, initial: true) { _, newMenu in
            loadedTabs.insert(newMenu)
        }
        .padding(10)
        .themedBackground(.card(tintColor: .backgroundColor(for: colorScheme)))
        .tabViewStyle(PageTabViewStyle(indexDisplayMode: .never))
        .animation(.easeInOut(duration: 0.2), value: menu)
    }
}

struct RouteHeaderView<Content: View>: View {
    var backRouteAction: () -> Void
    var contentView: Content
    @Environment(\.colorScheme) var colorScheme
    var body: some View {
        HStack {
            Button(action: {
                backRouteAction()
            }, label: {
                Image(systemName: "chevron.left")
                    .font(.title2)
            })
            .accessibilityLabel("Back")
            
            contentView
            Spacer()
        }
        .padding(.horizontal, 16)
        .themedBackground(.header(tintColor: .backgroundColor(for: colorScheme), height: 70))
    }
}


struct RouteContentView<T: RouteMenu & RawRepresentable>: View where T.RawValue == String {
    @Binding var menu: T
    @Environment(\.colorScheme) var colorScheme
    @Namespace var animation
    
    let animationMenuName: String
    
    var body: some View {
        VStack {
            MenuRouteView(menu: $menu, animationName: animationMenuName)
            TabViewByMenuRouteView(menu: $menu)
        }
    }
}
