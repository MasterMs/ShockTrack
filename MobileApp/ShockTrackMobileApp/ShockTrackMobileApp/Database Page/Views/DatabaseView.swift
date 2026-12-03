import SwiftUI

struct DatabaseView: View {
    @StateObject private var vm = DatabaseViewModel()

    @State private var searchText = ""
    @State private var carFilter: String?
    @State private var locationFilter: String?
    @State private var dateFilter: DateFilter = .any
    @State private var rangeStart = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    @State private var rangeEnd = Date()
    @State private var showingFilters = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 12) {
                    if filtersActive { summaryRow }
                    content
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Database")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search car, location or date")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image("ShockTrack Transparent")
                            .resizable()
                            .foregroundStyle(Theme.brand)
                            .frame(width: 30, height: 30)
                        Text("ShockTrack").font(.title3.bold())
                    }
                }
                .sharedBackgroundVisibility(.hidden)
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingFilters = true } label: {
                        Image(systemName: filtersActive
                              ? "line.3.horizontal.decrease.circle.fill"
                              : "line.3.horizontal.decrease.circle")
                    }
                    .accessibilityLabel("Filters")
                }
            }
            .sheet(isPresented: $showingFilters) { filterSheet }
            .refreshable { await vm.load() }
            .onAppear { Task { await vm.load() } }
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        let results = filteredRecordings
        if !results.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(results.enumerated()), id: \.element.id) { index, rec in
                    NavigationLink {
                        DatabaseDetailsView(recording: rec)
                    } label: {
                        RecordingListRow(recording: rec, showsThumbnail: false)
                    }
                    .buttonStyle(.plain)

                    if index < results.count - 1 {
                        Divider().padding(.leading, 94)
                    }
                }
            }
            .cardStyle(padding: 0)
        } else if vm.recordings.isEmpty && vm.isLoading {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        } else if vm.recordings.isEmpty, let msg = vm.errorMessage {
            Text(msg).foregroundStyle(.red).padding()
        } else if vm.recordings.isEmpty {
            ContentUnavailableView("No recordings yet", systemImage: "waveform")
        } else {
            ContentUnavailableView(
                "No matching recordings",
                systemImage: "magnifyingglass",
                description: Text("Try a different search or clear the filters.")
            )
        }
    }

    private var summaryRow: some View {
        HStack {
            Text("Showing \(filteredRecordings.count) of \(vm.recordings.count)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Clear") { clearFilters() }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.brand)
        }
    }

    // MARK: - Filter sheet

    private var filterSheet: some View {
        NavigationStack {
            Form {
                Section("Car") {
                    Picker("Car", selection: $carFilter) {
                        Text("All cars").tag(String?.none)
                        ForEach(carOptions, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                }

                Section("Location") {
                    Picker("Location", selection: $locationFilter) {
                        Text("All locations").tag(String?.none)
                        ForEach(locationOptions, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                }

                Section("Date") {
                    Picker("Date", selection: $dateFilter) {
                        ForEach(DateFilter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    if dateFilter == .custom {
                        DatePicker("From", selection: $rangeStart, in: ...rangeEnd, displayedComponents: .date)
                        DatePicker("To", selection: $rangeEnd, in: rangeStart..., displayedComponents: .date)
                    }
                }

                Section {
                    Button("Clear All Filters", role: .destructive) { clearFilters() }
                        .disabled(!filtersActive)
                }
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { showingFilters = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Filtering

    private var filtersActive: Bool {
        carFilter != nil || locationFilter != nil || dateFilter != .any
    }

    private var carOptions: [String] {
        Set(vm.recordings.map(\.displayTitle)).sorted()
    }

    private var locationOptions: [String] {
        Set(vm.recordings.compactMap(\.locationName)).sorted()
    }

    private var filteredRecordings: [RecordingDetails] {
        vm.recordings.filter { rec in
            matchesSearch(rec) && matchesCar(rec) && matchesLocation(rec) && matchesDate(rec)
        }
    }

    private func matchesSearch(_ rec: RecordingDetails) -> Bool {
        let tokens = searchText.split(whereSeparator: \.isWhitespace)
        guard !tokens.isEmpty else { return true }
        let dateText = rec.recordedAt?.formatted(.dateTime.month(.wide).day().year()) ?? ""
        let haystack = "\(rec.displayTitle) \(rec.locationName ?? "") \(dateText)"
        return tokens.allSatisfy { haystack.localizedCaseInsensitiveContains($0) }
    }

    private func matchesCar(_ rec: RecordingDetails) -> Bool {
        carFilter == nil || rec.displayTitle == carFilter
    }

    private func matchesLocation(_ rec: RecordingDetails) -> Bool {
        locationFilter == nil || rec.locationName == locationFilter
    }

    private func matchesDate(_ rec: RecordingDetails) -> Bool {
        guard dateFilter != .any else { return true }
        guard let date = rec.recordedAt else { return false }
        let cal = Calendar.current
        switch dateFilter {
        case .any:
            return true
        case .week:
            return date >= (cal.date(byAdding: .day, value: -7, to: Date()) ?? .distantPast)
        case .month:
            return date >= (cal.date(byAdding: .day, value: -30, to: Date()) ?? .distantPast)
        case .year:
            return cal.isDate(date, equalTo: Date(), toGranularity: .year)
        case .custom:
            let start = cal.startOfDay(for: rangeStart)
            let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: rangeEnd)) ?? .distantFuture
            return date >= start && date < end
        }
    }

    private func clearFilters() {
        carFilter = nil
        locationFilter = nil
        dateFilter = .any
    }
}
