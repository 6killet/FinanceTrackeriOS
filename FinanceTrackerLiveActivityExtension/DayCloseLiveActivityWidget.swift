import ActivityKit
import SwiftUI
import WidgetKit

private enum LiveActivityPalette {
    static let greenStart = Color(red: 0.086, green: 0.639, blue: 0.290)
    static let greenEnd = Color(red: 0.133, green: 0.773, blue: 0.369)
}

struct DayCloseLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DayCloseActivityAttributes.self) { context in
            DayCloseLiveActivityView(context: context)
                .activityBackgroundTint(LiveActivityPalette.greenStart)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.trailing) {
                    brandLabel(languageRawValue: context.attributes.languageRawValue)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        deadlineLabel(
                            until: context.state.endsAt,
                            languageRawValue: context.attributes.languageRawValue
                        )

                        Text(context.attributes.phrase)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(2)

                        actionRow(languageRawValue: context.attributes.languageRawValue)
                    }
                }
            } compactLeading: {
                appIcon
            } compactTrailing: {
                Text(localized("common.iggu", languageRawValue: context.attributes.languageRawValue))
                    .font(.caption2.weight(.black))
                    .foregroundStyle(.white)
            } minimal: {
                appIcon
            }
        }
    }

    private func deadlineLabel(until date: Date, languageRawValue: String) -> some View {
        HStack(spacing: 5) {
            Text(timerInterval: Date()...date, countsDown: true)
                .monospacedDigit()

            Text(localized("live_activity.deadline_suffix", languageRawValue: languageRawValue))
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(.white)
    }

    private func actionRow(languageRawValue: String) -> some View {
        HStack(spacing: 8) {
            activityLink(
                title: localized("live_activity.add_entry_button", languageRawValue: languageRawValue),
                url: "iggu://live-activity/add-entry"
            )
            activityLink(
                title: localized("live_activity.no_spend_button", languageRawValue: languageRawValue),
                url: "iggu://live-activity/no-spend"
            )
        }
    }

    private func activityLink(title: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            Text(title)
                .font(.caption.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity, minHeight: 34)
                .foregroundStyle(.white)
                .background(glassButtonBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var glassButtonBackground: some View {
        LiveActivityGlassButtonBackground(highlightHeight: 16)
    }

    private func brandLabel(languageRawValue: String) -> some View {
        HStack(spacing: 6) {
            appIcon

            Text(localized("common.iggu", languageRawValue: languageRawValue))
                .font(.caption.weight(.black))
                .foregroundStyle(.white)
        }
    }

    private var appIcon: some View {
        LiveActivityIgguMark()
            .frame(width: 18, height: 18)
    }
}

private struct DayCloseLiveActivityView: View {
    let context: ActivityViewContext<DayCloseActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(timerInterval: Date()...context.state.endsAt, countsDown: true)
                    .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(width: 54, alignment: .leading)

                Text(localized("live_activity.deadline_suffix", languageRawValue: context.attributes.languageRawValue))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.48)

                Spacer(minLength: 8)

                brandBadge
                    .fixedSize()
            }

            Text(context.attributes.phrase)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            HStack(spacing: 10) {
                Link(destination: URL(string: "iggu://live-activity/add-entry")!) {
                    Text(localized("live_activity.add_entry_button", languageRawValue: context.attributes.languageRawValue))
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .foregroundStyle(.white)
                        .background(glassButtonBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                Link(destination: URL(string: "iggu://live-activity/no-spend")!) {
                    Text(localized("live_activity.no_spend_button", languageRawValue: context.attributes.languageRawValue))
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .foregroundStyle(.white)
                        .background(glassButtonBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
        }
        .padding(16)
        .foregroundStyle(.white)
    }

    private var brandBadge: some View {
        HStack(spacing: 6) {
            LiveActivityIgguMark()
                .frame(width: 18, height: 18)

            Text(localized("common.iggu", languageRawValue: context.attributes.languageRawValue))
                .font(.caption.weight(.black))
                .foregroundStyle(.white)
        }
    }

    private var glassButtonBackground: some View {
        LiveActivityGlassButtonBackground(highlightHeight: 18)
    }
}

private struct LiveActivityGlassButtonBackground: View {
    let highlightHeight: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        LiveActivityPalette.greenEnd.opacity(0.84),
                        LiveActivityPalette.greenStart.opacity(0.64)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.20))
                    .frame(height: highlightHeight)
                    .blur(radius: 8)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.34), lineWidth: 0.8)
            }
            .shadow(color: Color.black.opacity(0.12), radius: 8, x: 0, y: 4)
    }
}

private struct LiveActivityIgguMark: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.22, green: 0.62, blue: 0.38))
                .overlay {
                    Circle()
                        .stroke(Color.white.opacity(0.92), lineWidth: 1)
                }

            Circle()
                .fill(Color(red: 0.72, green: 0.92, blue: 0.58))
                .frame(width: 16, height: 16)
                .offset(x: 2, y: 3)

            HStack(spacing: 7) {
                Circle()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: 3, height: 3)
                Circle()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: 3, height: 3)
            }
            .offset(y: -4)

            Circle()
                .fill(Color.black.opacity(0.55))
                .frame(width: 2.5, height: 2.5)
                .offset(x: 2, y: 5)
        }
    }
}

private func localized(_ key: String, languageRawValue: String) -> String {
    if let path = Bundle.main.path(forResource: languageRawValue, ofType: "lproj"),
       let bundle = Bundle(path: path) {
        let value = NSLocalizedString(key, tableName: "Localizable", bundle: bundle, value: key, comment: "")
        if value != key {
            return value
        }
    }

    if let path = Bundle.main.path(forResource: "en", ofType: "lproj"),
       let bundle = Bundle(path: path) {
        return NSLocalizedString(key, tableName: "Localizable", bundle: bundle, value: key, comment: "")
    }

    return key
}

@main
struct FinanceTrackerLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        DayCloseLiveActivityWidget()
    }
}
