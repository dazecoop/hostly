import AppKit
import SwiftUI

struct ContentView: View {
    @Bindable private var store = HostsStore.shared

    var body: some View {
        VStack(spacing: 0) {
            HostsTextView(text: $store.text, isEditable: store.isUnlocked && store.phase != .saving)
                .background(Color(nsColor: .textBackgroundColor))
            Divider()
            LockBar(store: store)
        }
        .navigationTitle("Hostly")
        .navigationSubtitle("/etc/hosts")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                SaveStatus(store: store)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Revert", systemImage: "arrow.uturn.backward") { store.revert() }
                    .help("Discard your changes")
                    .disabled(!store.isDirty || store.isBusy)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Save") { Task { await store.save() } }
                    .buttonStyle(.borderedProminent)
                    .help("Save to /etc/hosts (⌘S)")
                    .disabled(!store.isDirty || store.isBusy)
            }
        }
        .alert("Couldn't change the hosts file",
               isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("OK") { store.error = nil }
        } message: {
            Text(store.error ?? "")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.reloadIfClean()
        }
    }
}

/// The System Settings-style lock along the bottom edge.
private struct LockBar: View {
    let store: HostsStore

    var body: some View {
        HStack(spacing: 10) {
            Button { store.toggleLock() } label: {
                Image(systemName: store.isUnlocked ? "lock.open.fill" : "lock.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(store.isUnlocked ? Color.accentColor : .secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .disabled(store.isBusy)
            .help(store.isUnlocked ? "Lock" : "Unlock with Touch ID")

            Text(store.isUnlocked ? "Click the lock to prevent further changes."
                                  : "Click the lock to make changes.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)

            Spacer()

            Text(store.entryCount == 1 ? "1 entry" : "\(store.entryCount) entries")
                .font(.callout)
                .foregroundStyle(.tertiary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
        .animation(.snappy, value: store.isUnlocked)
    }
}

/// Edited · Saving… · Saved, beside the Save button.
private struct SaveStatus: View {
    let store: HostsStore

    var body: some View {
        Group {
            switch store.phase {
            case .unlocking:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Waiting for Touch ID…")
                }
            case .saving:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Saving…")
                }
            case .saved:
                Label("Saved", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            case .idle:
                if store.isDirty {
                    Text("Edited")
                } else {
                    Color.clear.frame(width: 1)
                }
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .fixedSize()
        .animation(.snappy, value: store.phase)
        .animation(.snappy, value: store.isDirty)
    }
}
