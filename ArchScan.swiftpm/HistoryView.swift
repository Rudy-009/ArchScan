import SwiftUI

struct HistoryView: View {
    @ObservedObject var store: ScanHistoryStore
    var onClose: () -> Void
    var onSelect: (BilateralResult) -> Void

    @State private var selectedResult: SavedScanResult?

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header
                HStack {
                    Text("Scan History")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(AppColor.text)
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(AppColor.text.opacity(0.4))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 16)

                if store.savedResults.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "clock.badge.questionmark")
                            .font(.system(size: 48))
                            .foregroundColor(AppColor.text.opacity(0.25))
                        Text("No saved results yet")
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .foregroundColor(AppColor.text.opacity(0.4))
                        Text("Save a scan result to see it here.")
                            .font(.system(size: 14))
                            .foregroundColor(AppColor.text.opacity(0.3))
                    }
                    Spacer()
                } else {
                    List {
                        ForEach(store.savedResults) { item in
                            HistoryRow(item: item)
                                .listRowBackground(Color.white)
                                .listRowInsets(EdgeInsets(top: 6, leading: 24, bottom: 6, trailing: 24))
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    selectedResult = item
                                }
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                store.delete(id: store.savedResults[index].id)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .sheet(item: $selectedResult) { item in
            ResultView(
                bilateralResult: item.result,
                onRescan: { selectedResult = nil },
                onSave: nil,
                onViewHistory: nil
            )
        }
    }
}

// MARK: - History Row

private struct HistoryRow: View {
    let item: SavedScanResult

    var body: some View {
        HStack(spacing: 14) {
            // Level color indicator
            RoundedRectangle(cornerRadius: 4)
                .fill(item.result.overallLevel.color)
                .frame(width: 6, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.result.overallLevel.rawValue)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(AppColor.text)
                Text(formattedDate(item.date))
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(AppColor.text.opacity(0.5))
            }

            Spacer()

            Text(String(format: "%.0f pts", item.result.overallScore))
                .font(.system(size: 15, weight: .medium, design: .monospaced))
                .foregroundColor(item.result.overallLevel.color)
        }
        .padding(.vertical, 8)
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
