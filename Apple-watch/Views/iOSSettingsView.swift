import SwiftUI

struct iOSSettingsView: View {
    @EnvironmentObject var connectivityManager: WatchConnectivityManager
    @State private var showingAlert = false

    var body: some View {
        NavigationStack {
            List {
                // Connection section
                Section {
                    HStack {
                        Label("Watch Status", systemImage: "applewatch")
                        Spacer()
                        Text(connectivityManager.isReachable ? "Connected" : "Disconnected")
                            .foregroundStyle(connectivityManager.isReachable ? .green : .secondary)
                    }

                    HStack {
                        Label("Session Active", systemImage: "bolt.fill")
                        Spacer()
                        Text(connectivityManager.isSessionActivated ? "Yes" : "No")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Connection")
                }

                // Data section
                Section {
                    HStack {
                        Label("Total Throws", systemImage: "figure.baseball")
                        Spacer()
                        Text("\(connectivityManager.receivedThrows.count)")
                            .foregroundStyle(.secondary)
                    }

                    Button(role: .destructive) {
                        showingAlert = true
                    } label: {
                        Label("Clear All Data", systemImage: "trash")
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("Clearing data will remove all throw history from this device")
                }

                // About section
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Build")
                        Spacer()
                        Text("2025.11.09")
                            .foregroundStyle(.secondary)
                    }

                    Link(destination: URL(string: "https://github.com")!) {
                        HStack {
                            Text("GitHub Repository")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                    }
                } header: {
                    Text("About")
                }

                // Technical info
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Technology Stack")
                            .font(.caption)
                            .fontWeight(.semibold)

                        TechStackBadge(name: "CoreMotion", color: .blue)
                        TechStackBadge(name: "CoreML", color: .purple)
                        TechStackBadge(name: "WatchConnectivity", color: .orange)
                        TechStackBadge(name: "HealthKit", color: .red)
                        TechStackBadge(name: "SwiftUI", color: .green)
                    }
                } header: {
                    Text("Technical Details")
                }
            }
            .navigationTitle("Settings")
            .alert("Clear All Data?", isPresented: $showingAlert) {
                Button("Cancel", role: .cancel) { }
                Button("Clear", role: .destructive) {
                    connectivityManager.receivedThrows.removeAll()
                    connectivityManager.receivedSession = nil
                }
            } message: {
                Text("This will permanently delete all throw data from this device. This action cannot be undone.")
            }
        }
    }
}

struct TechStackBadge: View {
    let name: String
    let color: Color

    var body: some View {
        HStack {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            Text(name)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    iOSSettingsView()
        .environmentObject(WatchConnectivityManager.shared)
}
