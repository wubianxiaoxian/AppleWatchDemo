import SwiftUI
import Charts

struct SessionResultsView: View {
    @EnvironmentObject var detectManager: ThrowDetectionManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(.green)

                        Text("Session Complete")
                            .font(.headline)

                        Text(formatDate(detectManager.currentSession.startTime))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top)

                    Divider()

                    // Summary stats
                    VStack(spacing: 16) {
                        // Total throws
                        StatRow(
                            icon: "figure.baseball",
                            label: "Total Throws",
                            value: "\(detectManager.currentSession.totalThrows)",
                            color: .blue
                        )

                        // Left hand throws
                        StatRow(
                            icon: "hand.point.left.fill",
                            label: "Left Hand",
                            value: "\(detectManager.currentSession.leftHandThrows)",
                            color: .purple
                        )

                        // Right hand throws
                        StatRow(
                            icon: "hand.point.right.fill",
                            label: "Right Hand",
                            value: "\(detectManager.currentSession.rightHandThrows)",
                            color: .orange
                        )

                        // Average confidence
                        StatRow(
                            icon: "chart.bar.fill",
                            label: "Avg Confidence",
                            value: String(format: "%.0f%%", detectManager.currentSession.averageConfidence * 100),
                            color: .green
                        )

                        // Max acceleration
                        StatRow(
                            icon: "speedometer",
                            label: "Max Acceleration",
                            value: String(format: "%.1f m/s²", detectManager.currentSession.maxPeakAcceleration),
                            color: .red
                        )

                        // Duration
                        StatRow(
                            icon: "clock.fill",
                            label: "Duration",
                            value: formatDuration(detectManager.currentSession.duration),
                            color: .cyan
                        )
                    }

                    // Distribution chart
                    if detectManager.currentSession.totalThrows > 0 {
                        Divider()

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Hand Distribution")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundStyle(.secondary)

                            HandDistributionChart(session: detectManager.currentSession)
                                .frame(height: 100)
                        }
                    }

                    Spacer()

                    // Done button
                    Button {
                        dismiss()
                    } label: {
                        Text("Done")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.blue)
                            .foregroundStyle(.white)
                            .cornerRadius(10)
                    }
                    .padding(.horizontal)
                }
                .padding()
            }
            .navigationTitle("Results")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%dm %ds", minutes, seconds)
    }
}

struct StatRow: View {
    let icon: String
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 30)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.caption)
                .fontWeight(.semibold)
        }
        .padding(.horizontal)
    }
}

struct HandDistributionChart: View {
    let session: ThrowingSession

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                // Left hand bar
                if session.leftHandThrows > 0 {
                    Rectangle()
                        .fill(.purple.gradient)
                        .frame(width: geometry.size.width * CGFloat(session.leftHandThrows) / CGFloat(session.totalThrows))
                        .overlay(
                            Text("\(session.leftHandThrows)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                        )
                }

                // Right hand bar
                if session.rightHandThrows > 0 {
                    Rectangle()
                        .fill(.orange.gradient)
                        .frame(width: geometry.size.width * CGFloat(session.rightHandThrows) / CGFloat(session.totalThrows))
                        .overlay(
                            Text("\(session.rightHandThrows)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(.white)
                        )
                }
            }
            .cornerRadius(8)
        }
    }
}

#Preview {
    SessionResultsView()
        .environmentObject({
            let manager = ThrowDetectionManager()
            // Add some sample data
            var session = ThrowingSession()
            for i in 0..<10 {
                let handedness: Handedness = i % 2 == 0 ? .left : .right
                let throwMotion = ThrowingMotion(
                    handedness: handedness,
                    confidence: Double.random(in: 0.7...0.95),
                    peakAcceleration: Double.random(in: 20...40),
                    peakRotation: Double.random(in: 5...12),
                    duration: Double.random(in: 0.5...1.5),
                    samples: []
                )
                session.addThrow(throwMotion)
            }
            manager.currentSession = session
            return manager
        }())
}
