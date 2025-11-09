import SwiftUI

struct ContentView: View {
    @EnvironmentObject var detectManager: ThrowDetectionManager
    @State private var showingResults = false

    var body: some View {
        NavigationStack {
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [.blue.opacity(0.3), .purple.opacity(0.3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                if detectManager.isDetecting {
                    // Active tracking view
                    TrackingView()
                } else {
                    // Start view
                    StartView()
                }
            }
            .navigationTitle("Throw Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingResults) {
                SessionResultsView()
            }
        }
    }
}

struct StartView: View {
    @EnvironmentObject var detectManager: ThrowDetectionManager
    @State private var isStarting = false
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        VStack(spacing: 20) {
            // Icon
            Image(systemName: "figure.baseball")
                .font(.system(size: 60))
                .foregroundStyle(.blue)
                .padding()

            // Title
            Text("Ready to Track")
                .font(.headline)

            Text("Start a session to detect throwing motions")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            Spacer()

            // Start button
            Button {
                startSession()
            } label: {
                HStack {
                    if isStarting {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "play.fill")
                        Text("Start Session")
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(.green)
                .foregroundStyle(.white)
                .cornerRadius(10)
            }
            .disabled(isStarting)
            .padding(.horizontal)

            // Settings button
            NavigationLink {
                SettingsView()
            } label: {
                Label("Settings", systemImage: "gear")
                    .font(.caption)
            }
        }
        .padding()
        .alert("Error", isPresented: $showError) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
    }

    private func startSession() {
        isStarting = true
        Task {
            do {
                try await detectManager.startDetection()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isStarting = false
        }
    }
}

struct TrackingView: View {
    @EnvironmentObject var detectManager: ThrowDetectionManager
    @EnvironmentObject var workoutManager: WorkoutManager
    @State private var showingSummary = false

    // Animation states
    @State private var pulseAnimation = false

    var body: some View {
        VStack(spacing: 15) {
            // Active indicator
            HStack {
                Circle()
                    .fill(.red)
                    .frame(width: 10, height: 10)
                    .scaleEffect(pulseAnimation ? 1.3 : 1.0)
                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: pulseAnimation)

                Text("TRACKING")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(.red)
            }
            .onAppear {
                pulseAnimation = true
            }

            Divider()

            // Throw count
            VStack(spacing: 5) {
                Text("\(detectManager.throwCount)")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(.blue)
                    .contentTransition(.numericText())

                Text("Throws")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Left/Right breakdown
            HStack(spacing: 30) {
                // Left hand
                VStack(spacing: 4) {
                    Text("\(detectManager.currentSession.leftHandThrows)")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .contentTransition(.numericText())
                    Text("👈 Left")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .frame(height: 30)

                // Right hand
                VStack(spacing: 4) {
                    Text("\(detectManager.currentSession.rightHandThrows)")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .contentTransition(.numericText())
                    Text("Right 👉")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)

            // Workout metrics
            if workoutManager.isWorkoutActive {
                VStack(spacing: 8) {
                    Divider()

                    HStack {
                        // Heart rate
                        if workoutManager.heartRate > 0 {
                            HStack(spacing: 4) {
                                Image(systemName: "heart.fill")
                                    .foregroundStyle(.red)
                                    .font(.caption)
                                Text("\(Int(workoutManager.heartRate))")
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }
                        }

                        Spacer()

                        // Duration
                        Text(formatDuration(workoutManager.duration))
                            .font(.caption)
                            .fontWeight(.medium)
                            .monospacedDigit()

                        Spacer()

                        // Calories
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill")
                                .foregroundStyle(.orange)
                                .font(.caption)
                            Text("\(Int(workoutManager.activeEnergy))")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                    }
                }
            }

            Spacer()

            // Control buttons
            HStack(spacing: 15) {
                // Pause button
                Button {
                    detectManager.pauseDetection()
                } label: {
                    Image(systemName: "pause.fill")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                        .background(.orange.opacity(0.2))
                        .foregroundStyle(.orange)
                        .cornerRadius(25)
                }

                // Stop button
                Button {
                    stopSession()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                        .background(.red.opacity(0.2))
                        .foregroundStyle(.red)
                        .cornerRadius(25)
                }
            }
        }
        .padding()
        .sheet(isPresented: $showingSummary) {
            SessionResultsView()
        }
    }

    private func stopSession() {
        Task {
            try? await detectManager.stopDetection()
            showingSummary = true
        }
    }

    private func formatDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

#Preview {
    ContentView()
        .environmentObject(ThrowDetectionManager())
}
