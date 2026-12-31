import ActivityKit
import SwiftUI
import WidgetKit

@main
struct LiveBundle: WidgetBundle {
    var body: some Widget { FocusLive() }
}

struct FocusLive: Widget {
    private let red = Color(red: 0.93, green: 0.25, blue: 0.2)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { c in
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(c.attributes.island)、集中中").font(.system(size: 15, weight: .bold))
                    Spacer()
                    time(c).font(.custom("HiraMinProN-W6", size: 34)).monospacedDigit().multilineTextAlignment(.trailing)
                }
                if !c.isStale { ProgressView(timerInterval: c.state.start...c.state.end, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }.tint(red) }
                Text(c.isStale ? "守りきりました。もう触って大丈夫です。" : "ここで時間を見てもセーフ。開くと滅亡します。").font(.system(size: 13, weight: .medium)).opacity(0.75)
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(.black.opacity(0.85))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(c.attributes.island).font(.system(size: 15, weight: .bold)) }
                DynamicIslandExpandedRegion(.trailing) { time(c).monospacedDigit().frame(maxWidth: 90, alignment: .trailing) }
                DynamicIslandExpandedRegion(.bottom) { Text(c.isStale ? "守りきりました。" : "ほかのアプリを使うと滅亡します。").font(.system(size: 13)) }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(red)
            } compactTrailing: {
                time(c).monospacedDigit().frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(red)
            }
        }
    }

    @ViewBuilder private func time(_ c: ActivityViewContext<FocusAttributes>) -> some View {
        if c.isStale { Text("完走") } else { Text(timerInterval: c.state.start...c.state.end, countsDown: true) }
    }
}
