import SwiftUI
import OSLog
import os

let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.sojubada.tvlab", category: "Lifecycle")

@main
struct TVLabApp: App {
    init() {
        let s = Checks.system(availableMB: Int(os_proc_available_memory() / 1_048_576))
        log.info("start | \(s.map { "\($0.id)=\($0.detail)" }.joined(separator: " "), privacy: .public)")
    }
    var body: some Scene { WindowGroup { HomeView() } }
}

struct HomeView: View {
    @State private var count = 0
    var body: some View {
        NavigationStack {
            VStack(spacing: 36) {
                Text("TVLab").font(.system(size: 90, weight: .bold)).accessibilityIdentifier("title")
                Text("입력 횟수 \(count)").font(.title2).accessibilityIdentifier("count")
                Button("입력 시험") {
                    count += 1
                    log.info("select | count=\(count)")
                }.accessibilityIdentifier("btn-count")
                NavigationLink("기기 점검") { ResultsView(title: "기기 점검") { Checks.system(availableMB: Int(os_proc_available_memory() / 1_048_576)) } }
                    .accessibilityIdentifier("btn-system")
                NavigationLink("저장 경로 점검") { ResultsView(title: "저장 경로 점검") { Checks.storage() } }
                    .accessibilityIdentifier("btn-storage")
            }.font(.title3)
        }
    }
}

struct ResultsView: View {
    let title: String
    let load: () -> [CheckResult]
    @State private var rows: [CheckResult] = []
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(title).font(.title2).bold().accessibilityIdentifier("page-title")
            List(rows) { r in
                Button {} label: {
                    HStack {
                        Image(systemName: r.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(r.ok ? .green : .red)
                        Text(r.title)
                        Spacer()
                        Text(r.detail)
                    }.font(.title3)
                }.accessibilityIdentifier("row-\(r.id)")
            }
        }
        .onAppear {
            rows = load()
            for r in rows { log.info("check | \(r.id, privacy: .public) ok=\(r.ok) \(r.detail, privacy: .public)") }
        }
    }
}
