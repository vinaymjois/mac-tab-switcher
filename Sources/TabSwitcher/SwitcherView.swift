import SwiftUI

struct SwitcherView: View {
    static let cardWidth: CGFloat = 220
    static let cardHeight: CGFloat = 170
    /// Size in points of the preview area inside each card. Thumbnails are captured at this size, not the window's size.
    static let previewSize = CGSize(width: cardWidth - 20, height: cardHeight - 60)

    @ObservedObject var model: SwitcherModel
    let onSelect: (Int) -> Void
    let onClose: (WindowItem) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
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
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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
                Text(item.displayTitle)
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
