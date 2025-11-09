import SwiftUI
import Charts

struct StatisticsView: View {
    @EnvironmentObject var connectivityManager: WatchConnectivityManager

    var body: some View {
        NavigationStack {
            ScrollView {
                if connectivityManager.receivedThrows.isEmpty {
                    ContentUnavailableView(
                        "No Data Yet",
                        systemImage: "chart.bar.xaxis",
                        description: Text("Statistics will appear once you start tracking throws")
                    )
                } else {
                    VStack(spacing: 24) {
                        // Hand distribution chart
                        HandDistributionSection(throwsList: connectivityManager.receivedThrows)

                        // Acceleration distribution
                        AccelerationChartSection(throwsList: connectivityManager.receivedThrows)

                        // Confidence over time
                        ConfidenceChartSection(throwsList: connectivityManager.receivedThrows)

                        // Performance metrics
                        PerformanceMetricsSection(throwsList: connectivityManager.receivedThrows)
                    }
                    .padding()
                }
            }
            .navigationTitle("Statistics")
            .background(Color(.systemGroupedBackground))
        }
    }
}

struct HandDistributionSection: View {
    let throwsList: [ThrowingMotion]

    var leftCount: Int {
        throwsList.filter { $0.handedness == .left }.count
    }

    var rightCount: Int {
        throwsList.filter { $0.handedness == .right }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Hand Distribution")
                .font(.headline)

            HStack(spacing: 20) {
                // Left hand
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(Color.purple.opacity(0.3), lineWidth: 10)

                        Circle()
                            .trim(from: 0, to: CGFloat(leftCount) / CGFloat(throwsList.count))
                            .stroke(Color.purple, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))

                        VStack {
                            Text("\(leftCount)")
                                .font(.title)
                                .fontWeight(.bold)
                            Text("👈")
                                .font(.title3)
                        }
                    }
                    .frame(width: 100, height: 100)

                    Text("Left Hand")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(String(format: "%.0f%%", Double(leftCount) / Double(throwsList.count) * 100))
                        .font(.caption)
                        .fontWeight(.semibold)
                }

                Spacer()

                // Right hand
                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .stroke(Color.orange.opacity(0.3), lineWidth: 10)

                        Circle()
                            .trim(from: 0, to: CGFloat(rightCount) / CGFloat(throwsList.count))
                            .stroke(Color.orange, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                            .rotationEffect(.degrees(-90))

                        VStack {
                            Text("\(rightCount)")
                                .font(.title)
                                .fontWeight(.bold)
                            Text("👉")
                                .font(.title3)
                        }
                    }
                    .frame(width: 100, height: 100)

                    Text("Right Hand")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Text(String(format: "%.0f%%", Double(rightCount) / Double(throwsList.count) * 100))
                        .font(.caption)
                        .fontWeight(.semibold)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct AccelerationChartSection: View {
    let throwsList: [ThrowingMotion]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Acceleration Distribution")
                .font(.headline)

            Chart(throwsList) { throwMotion in
                BarMark(
                    x: .value("Index", throwMotion.timestamp),
                    y: .value("Acceleration", throwMotion.peakAcceleration)
                )
                .foregroundStyle(throwMotion.handedness == .left ? Color.purple : Color.orange)
            }
            .frame(height: 200)

            HStack {
                Label("Left Hand", systemImage: "circle.fill")
                    .font(.caption)
                    .foregroundStyle(.purple)

                Spacer()

                Label("Right Hand", systemImage: "circle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct ConfidenceChartSection: View {
    let throwsList: [ThrowingMotion]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Confidence Over Time")
                .font(.headline)

            Chart(Array(throwsList.enumerated()), id: \.offset) { index, throwMotion in
                LineMark(
                    x: .value("Throw", index + 1),
                    y: .value("Confidence", throwMotion.confidence * 100)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(.blue.gradient)

                PointMark(
                    x: .value("Throw", index + 1),
                    y: .value("Confidence", throwMotion.confidence * 100)
                )
                .foregroundStyle(.blue)
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisValueLabel {
                        if let intValue = value.as(Double.self) {
                            Text("\(Int(intValue))%")
                        }
                    }
                }
            }
            .frame(height: 200)

            Text("Average: \(String(format: "%.0f%%", throwsList.map { $0.confidence }.reduce(0, +) / Double(throwsList.count) * 100))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct PerformanceMetricsSection: View {
    let throwsList: [ThrowingMotion]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Performance Metrics")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                MetricCard(
                    title: "Max Acceleration",
                    value: String(format: "%.1f m/s²", throwsList.map { $0.peakAcceleration }.max() ?? 0),
                    icon: "speedometer",
                    color: .red
                )

                MetricCard(
                    title: "Avg Acceleration",
                    value: String(format: "%.1f m/s²", throwsList.map { $0.peakAcceleration }.reduce(0, +) / Double(throwsList.count)),
                    icon: "arrow.up.arrow.down",
                    color: .orange
                )

                MetricCard(
                    title: "Max Rotation",
                    value: String(format: "%.1f rad/s", throwsList.map { $0.peakRotation }.max() ?? 0),
                    icon: "rotate.3d",
                    color: .blue
                )

                MetricCard(
                    title: "Avg Duration",
                    value: String(format: "%.2fs", throwsList.map { $0.duration }.reduce(0, +) / Double(throwsList.count)),
                    icon: "timer",
                    color: .green
                )
            }
        }
        .padding()
        .background(.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.05), radius: 5, y: 2)
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .font(.title3)

            Text(value)
                .font(.title3)
                .fontWeight(.bold)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

#Preview {
    StatisticsView()
        .environmentObject({
            let manager = WatchConnectivityManager.shared
            for i in 0..<30 {
                let handedness: Handedness = i % 3 == 0 ? .left : .right
                let throwMotion = ThrowingMotion(
                    timestamp: Date().addingTimeInterval(-Double(i * 300)),
                    handedness: handedness,
                    confidence: Double.random(in: 0.7...0.95),
                    peakAcceleration: Double.random(in: 20...40),
                    peakRotation: Double.random(in: 5...12),
                    duration: Double.random(in: 0.5...1.5),
                    samples: []
                )
                manager.receivedThrows.append(throwMotion)
            }
            return manager
        }())
}
