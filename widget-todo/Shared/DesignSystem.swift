import SwiftUI
import SwiftData
import UIKit

// MARK: - Palette

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
    }

    /// Grouped list background — light gray in light mode, elevated dark in dark mode.
    static let background = Color(uiColor: .systemGroupedBackground)
    /// Cards, input bars, and widget surfaces.
    static let surface = Color(uiColor: .systemBackground)
    /// Primary text.
    static let ink = Color(uiColor: .label)
    /// Single accent for actions, tabs, and interactive elements.
    static let accent = Color(light: Color(hex: 0x007AFF), dark: Color(hex: 0x0A84FF))
    /// Muted bucket tints — widget section headers only.
    static let bucketToday = Color(light: Color(hex: 0x007AFF), dark: Color(hex: 0x0A84FF))
    static let bucketTomorrow = Color(light: Color(hex: 0x8E8E93), dark: Color(hex: 0x98989D))
    static let bucketSomeday = Color(light: Color(hex: 0xAEAEB2), dark: Color(hex: 0x636366))
    static let bucketCompleted = Color(light: Color(hex: 0x8E8E93), dark: Color(hex: 0x98989D))
}

extension TaskCategory {
    var bucketColor: Color {
        switch self {
        case .today: .bucketToday
        case .tomorrow: .bucketTomorrow
        case .someday: .bucketSomeday
        case .completed: .bucketCompleted
        }
    }
}

// MARK: - Shared models

struct GhostRow: Identifiable {
    let id: UUID
    let title: String
    let completedAt: Date
}

// MARK: - Components

struct TaskRowLabel: View {
    let title: String
    var isCompleted = false
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.body)
                .foregroundStyle(isCompleted ? Color.secondary : Color.primary)
                .strikethrough(isCompleted)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
    }
}

struct TaskInputBar: View {
    @Binding var text: String
    var placeholder = "New task"
    var onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            TextField(placeholder, text: $text)
                .font(.body)
                .submitLabel(.done)
                .onSubmit(onSubmit)

            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                Button(action: onSubmit) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Color.accent)
                }
                .buttonStyle(.plain)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 0.5)
        }
        .animation(.easeOut(duration: 0.15), value: text.isEmpty)
    }
}

struct TaskCountBadge: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.secondary)
            .monospacedDigit()
    }
}

struct EmptyTasksView: View {
    let title: String
    let systemImage: String
    var hint = "Add one below"

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
                .foregroundStyle(.secondary)
        } description: {
            Text(hint)
                .foregroundStyle(.tertiary)
        }
    }
}

// MARK: - List styling

extension View {
    func taskListStyle() -> some View {
        self
            .listStyle(.plain)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            .listRowBackground(Color.clear)
            .scrollContentBackground(.hidden)
            .background(Color.background)
    }
}

// MARK: - Bulk delete

/// Inline "Deleting…" indicator shown in a bulk-action bar while background
/// `deleteTask` calls for a batch are still in flight.
struct BulkDeleteProgressView: View {
    var body: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("Deleting…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

extension View {
    /// Confirmation dialog for a destructive bulk-delete action, shared by every
    /// multi-select bulk-delete flow (Someday, Completed).
    func bulkDeleteConfirmation(isPresented: Binding<Bool>, count: Int, onConfirm: @escaping () -> Void) -> some View {
        confirmationDialog(
            "Delete \(count) tasks?",
            isPresented: isPresented,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                onConfirm()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

// MARK: - Widget components

/// Subtle leading accent for widget rows where multiple buckets appear together.
struct WidgetTaskRow: View {
    let title: String
    var strikethrough = false
    var accent: Color? = nil

    var body: some View {
        Text(title)
            .font(.subheadline)
            .lineLimit(1)
            .strikethrough(strikethrough)
            .foregroundStyle(strikethrough ? Color.secondary : Color.primary)
            .padding(.leading, accent != nil ? 10 : 0)
            .overlay(alignment: .leading) {
                if let accent {
                    Circle()
                        .fill(accent.opacity(0.85))
                        .frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct WidgetSectionHeader: View {
    let title: String
    let count: Int
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            if count > 0 {
                Text("\(count)")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(tint)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
        }
    }
}
