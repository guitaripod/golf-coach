import ActivityKit
import SwiftUI
import WidgetKit

@main
struct GolfCoachWidgetBundle: WidgetBundle {
    var body: some Widget {
        AnalysisLiveActivity()
    }
}

struct AnalysisLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AnalysisAttributes.self) { context in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "figure.golf")
                    Text("Analyzing \(context.attributes.club) swing")
                        .font(.headline)
                    Spacer()
                    Text("\(Int(context.state.progress * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: context.state.progress)
                    .tint(.accentColor)
                Text(context.state.note.isEmpty ? context.state.stage.replacingOccurrences(of: "_", with: " ") : context.state.note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .padding()
            .activityBackgroundTint(Color(.systemBackground))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.club, systemImage: "figure.golf")
                        .font(.caption)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(Int(context.state.progress * 100))%")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: context.state.progress)
                            .tint(.accentColor)
                        Text(context.state.note.isEmpty ? context.state.stage.replacingOccurrences(of: "_", with: " ") : context.state.note)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            } compactLeading: {
                Image(systemName: "figure.golf")
            } compactTrailing: {
                Text("\(Int(context.state.progress * 100))%")
                    .font(.caption2.monospacedDigit())
            } minimal: {
                Image(systemName: "figure.golf")
            }
            .keylineTint(.accentColor)
        }
    }
}
