//
//  HomeView.swift
//  ShockTrack
//
//  Created by Nicholas Sullivan on 2025-10-30.
//

import SwiftUI
import FirebaseAuthSwiftUI
internal import FirebaseAuth

struct HomeView: View {
    @Binding var selectedTab: Int
    @Environment(AuthService.self) private var authService
    @State private var vm = CommunityPostsViewModel()
    @StateObject private var recentDB = DatabaseViewModel()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {

                    Text("Welcome Back\(firstName.map { ", \($0)" } ?? "")")
                        .font(.title3.bold())

                    // Start banner
                    Button {
                        selectedTab = 1 // Live Data tab
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 36))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Start New Recording").font(.headline)
                                Text("Set up your vehicle and go").font(.subheadline).opacity(0.85)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.body.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(16)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    // Recent recordings
                    SectionHeader(title: "Recent Recordings", actionTitle: "See All") {
                        selectedTab = 3 // Database tab
                    }
                    if recentDB.recordings.isEmpty {
                        Text(recentDB.isLoading ? "Loading…" : "No recordings yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(recentDB.recordings.enumerated()), id: \.element.id) { index, rec in
                                Button { selectedTab = 3 } label: {
                                    RecordingListRow(recording: rec, showsThumbnail: false)
                                }
                                    .buttonStyle(.plain)
                                if index < recentDB.recordings.count - 1 {
                                    Divider().padding(.leading, 94)
                                }
                            }
                        }
                        .cardStyle(padding: 0)
                    }

                    // Community posts
                    SectionHeader(title: "Latest Community Posts", actionTitle: "See All") {
                        selectedTab = 2 // Community tab
                    }
                    let latest = Array(vm.posts.prefix(3))
                    if latest.isEmpty {
                        Text("No posts yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(latest.enumerated()), id: \.element.id) { index, post in
                                CommunityPostRow(post: post)
                                if index < latest.count - 1 { Divider().padding(.leading, 14) }
                            }
                        }
                        .cardStyle(padding: 0)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle("ShockTrack")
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
                    Button {
                        authService.isPresented = true
                    } label: {
                        Image(systemName: "person.crop.circle").imageScale(.large)
                    }
                    .accessibilityLabel("Account")
                }
            }
        }
        .onAppear {
            vm.start()                                  // community posts
            Task { await recentDB.load(limit: 3) }      // database entries
        }
        .onDisappear { vm.stop() }
    }

    private var firstName: String? {
        guard let displayName = authService.currentUser?.displayName, !displayName.isEmpty else { return nil }
        return displayName.split(separator: " ").first.map(String.init)
    }
}

// Compact post row for the home screen
struct CommunityPostRow: View {
    let post: CommunityPost

    var body: some View {
        NavigationLink(destination: CommunityPostDetail(post: post)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(post.title).font(.headline).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.brand)
                }
                Text(post.car).font(.caption).foregroundStyle(.secondary)
                
                Image(post.assetImageName ?? "RX7")
                    .resizable()
                    .scaledToFill()
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                
                Text(post.content).font(.subheadline).lineLimit(2)
                HStack(spacing: 16) {
                    Label("\(post.likeCount)", systemImage: "heart")
                    Label("\(post.comments ?? 0)", systemImage: "text.bubble")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MainTabView: View {
    
    @Environment(AuthService.self) private var authService
    
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }
                .tag(0)

            LiveDataView()
                .tabItem {
                    Label("Live Data", systemImage: "waveform.path.ecg")
                }
                .tag(1)

            CommunityView()
                .tabItem {
                    Label("Community", systemImage: "person.3.fill")
                }
                .tag(2)

            DatabaseView()
                .tabItem {
                    Label("Database", systemImage: "archivebox.fill")
                }
                .tag(3)
        }
    }
}
 
 
