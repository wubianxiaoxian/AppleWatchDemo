import SwiftUI
import Charts

struct DashboardView: View {
    @EnvironmentObject var connectivityManager: WatchConnectivityManager

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Connection status
                    ConnectionStatusCard(isConnected: connectivityManager.isReachable)

                    // Latest session summary
                    if let session = connectivityManager.receivedSession {
                        LatestSessionCard(session: session)
                    } else {
                        PlaceholderCard()
                    }

                    // Recent throws
                    if !connectivityManager.receivedThrows.isEmpty {
                        RecentThrowsCard(throwsList: Array(connectivityManager.receivedThrows.suffix(5)))
                    }

                    // Quick stats
                    if let session = connectivityManager.receivedSession {
                        QuickStatsGrid(session: session)
                    }
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .background(Color(.systemGroupedBackground))
        }
    }
}

struct ConnectionStatusCard: View {
    let isConnected: Bool

    var body: some View {
        HStack {
            Image(systemName: isConnected ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .foregroundStyle(isConnected ? .green : .orange)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text("Apple Watch")
                    .font(.headline)
                Text(isConnected ? "Connected" : "Not Connected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isConnected {
                Image(systemName: "applewatch")
                    .font(.title)
                    .foregroundStyle(.blue)
            }
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct LatestSessionCard: View {
    let session: ThrowingSession

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Latest Session")
                    .font(.headline)

                Spacer()

                Text(session.startTime, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack(spacing: 30) {
                // Total
                VStack(spacing: 8) {
                    Text("\(session.totalThrows)")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.blue)
                    Text("Total Throws")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .frame(height: 50)

                // Left
                VStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Text("\(session.leftHandThrows)")
                            .font(.title)
                            .fontWeight(.semibold)
                        Text("👈")
                            .font(.title2)
                    }
                    Text("Left Hand")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .frame(height: 50)

                // Right
                VStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Text("👉")
                            .font(.title2)
                        Text("\(session.rightHandThrows)")
                            .font(.title)
                            .fontWeight(.semibold)
                    }
                    Text("Right Hand")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            // Confidence indicator
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Average Confidence")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.0f%%", session.averageConfidence * 100))
                        .font(.caption)
                        .fontWeight(.semibold)
                }

                ProgressView(value: session.averageConfidence)
                    .tint(.green)
            }
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct PlaceholderCard: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "figure.baseball")
                .font(.system(size: 60))
                .foregroundStyle(.gray.opacity(0.5))

            Text("No Active Session")
                .font(.headline)
                .foregroundStyle(.secondary)

            Text("Start tracking on your Apple Watch")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct RecentThrowsCard: View {
    let throwsList: [ThrowingMotion]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Throws")
                .font(.headline)

            ForEach(throwsList) { throwMotion in
                HStack {
                    // Handedness icon
                    Text(throwMotion.handedness.emoji)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(throwMotion.handedness.displayName + " Hand")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        Text(throwMotion.timestamp, style: .time)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // Confidence badge
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(throwMotion.confidence > 0.8 ? .green : .orange)
                        Text(String(format: "%.0f%%", throwMotion.confidence * 100))
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                }
                .padding(.vertical, 8)

                if throwMotion.id != throwsList.last?.id {
                    Divider()
                }
            }
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct QuickStatsGrid: View {
    let session: ThrowingSession

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
            StatCard(
                icon: "speedometer",
                title: "Max Acceleration",
                value: String(format: "%.1f m/s²", session.maxPeakAcceleration),
                color: .red
            )

            StatCard(
                icon: "clock.fill",
                title: "Duration",
                value: formatDuration(session.duration),
                color: .cyan
            )

            StatCard(
                icon: "arrow.up.arrow.down",
                title: "Avg Acceleration",
                value: String(format: "%.1f m/s²", session.averagePeakAcceleration),
                color: .orange
            )

            StatCard(
                icon: "chart.bar.fill",
                title: "Confidence",
                value: String(format: "%.0f%%", session.averageConfidence * 100),
                color: .green
            )
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}

struct StatCard: View {
    let icon: String
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .font(.title2)

                Spacer()
            }

            Text(value)
                .font(.title3)
                .fontWeight(.bold)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

#Preview {
    DashboardView()
        .environmentObject({
            let manager = WatchConnectivityManager.shared
            // Add sample data
            var session = ThrowingSession()
            for i in 0..<15 {
                let handedness: Handedness = i % 3 == 0 ? .left : .right
                let throwMotion = ThrowingMotion(
                    handedness: handedness,
                    confidence: Double.random(in: 0.7...0.95),
                    peakAcceleration: Double.random(in: 20...40),
                    peakRotation: Double.random(in: 5...12),
                    duration: Double.random(in: 0.5...1.5),
                    samples: []
                )
                session.addThrow(throwMotion)
                manager.receivedThrows.append(throwMotion)
            }
            manager.receivedSession = session
            return manager
        }())
}
