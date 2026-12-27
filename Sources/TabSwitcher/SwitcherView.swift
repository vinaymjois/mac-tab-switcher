import SwiftUI

struct SwitcherView: View {
    static let cardWidth: CGFloat = 220
    static let cardHeight: CGFloat = 170
    /// Size in points of the preview area inside each card. Thumbnails are captured at this size, not the window's size.
    static let previewSize = CGSize(width: cardWidth - 20, height: cardHeight - 60)
    static let listWidth: CGFloat = 520
    static let rowHeight: CGFloat = 40
    static let searchBarHeight: CGFloat = 32

    @ObservedObject var model: SwitcherModel
    let onSelect: (Int) -> Void
    let onClose: (WindowItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Group {
                if model.visibleItems.isEmpty {
                    Text("No matching windows")
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if model.style == .list {
                    listView
                } else {
                    cardStrip
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Shows what has been typed so far. Empty, it shows a hint that typing filters the windows.
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            if model.query.isEmpty {
                Text("Type to filter windows")
                    .foregroundColor(.secondary)
            } else {
                Text(model.query)
                    .foregroundColor(.primary)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 16)
        .frame(height: Self.searchBarHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cardStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(model.visibleItems.enumerated()), id: \.element.id) { index, item in
                        card(for: item, selected: index == model.selectedIndex)
                            .id(index)
                            .contentShape(Rectangle())
                            .overlay(alignment: .topLeading) {
                                Button { onClose(item) } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Quit \(item.appName)")
                                .padding(4)
                            }
                            .onHover { hovering in
                                if hovering { model.selectedIndex = index }
                            }
                            .onTapGesture { onSelect(index) }
                    }
                }
                .padding(20)
            }
            .onChange(of: model.selectedIndex) { newValue in
                withAnimation(.easeInOut(duration: 0.15)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
            // Each open bumps the generation, so the initial selection is scrolled into view too.
            // onAppear covers the first open, when the view is created after the selection is set.
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo(model.selectedIndex, anchor: .center)
                }
            }
            .onChange(of: model.generation) { _ in
                DispatchQueue.main.async {
                    proxy.scrollTo(model.selectedIndex, anchor: .center)
                }
            }
        }
    }

    /// Rows with app icon, app name, and title. No thumbnails are captured in this style.
    private var listView: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 2) {
                    ForEach(Array(model.visibleItems.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 10) {
                            Image(nsImage: item.icon)
                                .resizable()
                                .frame(width: 22, height: 22)
                            MatchHighlight.text(item.appName, matching: model.query)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            if !item.title.isEmpty && item.title != item.appName {
                                MatchHighlight.text(item.title, matching: model.query)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: Self.rowHeight)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(index == model.selectedIndex ? Color.accentColor.opacity(0.35) : Color.clear)
                        )
                        .id(index)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if hovering { model.selectedIndex = index }
                        }
                        .onTapGesture { onSelect(index) }
                    }
                }
                .padding(20)
            }
            .onChange(of: model.selectedIndex) { newValue in
                withAnimation(.easeInOut(duration: 0.15)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
            .onChange(of: model.generation) { _ in
                DispatchQueue.main.async {
                    proxy.scrollTo(model.selectedIndex, anchor: .center)
                }
            }
        }
    }

    private func card(for item: WindowItem, selected: Bool) -> some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                if let thumb = model.thumbnails[item.id] {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(6)
                } else {
                    Image(nsImage: item.icon)
                        .resizable()
                        .frame(width: 48, height: 48)
                }
            }
            .frame(width: Self.previewSize.width, height: Self.previewSize.height)

            HStack(spacing: 6) {
                Image(nsImage: item.icon)
                    .resizable()
                    .frame(width: 16, height: 16)
                MatchHighlight.text(item.displayTitle, matching: model.query)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .font(.system(size: 12))
                    .foregroundColor(.primary)
            }
            .frame(width: Self.cardWidth - 20)
        }
        .padding(10)
        .frame(width: Self.cardWidth, height: Self.cardHeight)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.35) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 2)
        )
    }
}
