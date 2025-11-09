import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var connectivityManager: WatchConnectivityManager

    var body: some View {
        NavigationStack {
            List {
                if connectivityManager.receivedThrows.isEmpty {
                    ContentUnavailableView(
                        "No Throws Yet",
                        systemImage: "figure.baseball",
                        description: Text("Throws detected by your Apple Watch will appear here")
                    )
                } else {
                    ForEach(connectivityManager.receivedThrows.reversed()) { throwMotion in
                        ThrowRow(throwMotion: throwMotion)
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                if !connectivityManager.receivedThrows.isEmpty {
                    Button {
                        // Clear history
                        connectivityManager.receivedThrows.removeAll()
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
    }
}

struct ThrowRow: View {
    let throwMotion: ThrowingMotion

    var body: some View {
        HStack(spacing: 16) {
            // Hand indicator
            ZStack {
                Circle()
                    .fill(throwMotion.handedness == .left ? Color.purple.opacity(0.2) : Color.orange.opacity(0.2))
                    .frame(width: 50, height: 50)

                Text(throwMotion.handedness.emoji)
                    .font(.title2)
            }

            // Details
            VStack(alignment: .leading, spacing: 6) {
                Text(throwMotion.handedness.displayName + " Hand Throw")
                    .font(.headline)

                HStack(spacing: 12) {
                    Label {
                        Text(throwMotion.timestamp, style: .time)
                    } icon: {
                        Image(systemName: "clock")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    Label(String(format: "%.0f%%", throwMotion.confidence * 100), systemImage: "checkmark.seal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Metrics
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    Image(systemName: "speedometer")
                        .font(.caption2)
                        .foregroundStyle(.red)
                    Text(String(format: "%.1f", throwMotion.peakAcceleration))
                        .font(.caption)
                        .fontWeight(.medium)
                }

                HStack(spacing: 4) {
                    Image(systemName: "rotate.3d")
                        .font(.caption2)
                        .foregroundStyle(.blue)
                    Text(String(format: "%.1f", throwMotion.peakRotation))
                        .font(.caption)
                        .fontWeight(.medium)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    HistoryView()
        .environmentObject({
            let manager = WatchConnectivityManager.shared
            for i in 0..<20 {
                let handedness: Handedness = i % 2 == 0 ? .left : .right
                let throwMotion = ThrowingMotion(
                    timestamp: Date().addingTimeInterval(-Double(i * 3600)),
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
