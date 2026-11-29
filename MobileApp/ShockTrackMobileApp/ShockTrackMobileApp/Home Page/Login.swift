//
//  Login.swift
//  ShockTrackMobileApp
//
//  Created by Nicholas Sullivan on 2026-09-25.
//

import FirebaseAppleSwiftUI
import FirebaseAuthSwiftUI
import FirebaseGoogleSwiftUI
import SwiftUI

struct ContentView: View {
    let authService: AuthService
    
    init() {
        // Create configuration with options
        let configuration = AuthConfiguration(
            //shouldAutoUpgradeAnonymousUsers: true,
            tosUrl: URL(string: "https://example.com/tos"),
            privacyPolicyUrl: URL(string: "https://example.com/privacy")
        )
        
        // Initialize AuthService with multiple providers
        authService = AuthService(configuration: configuration)
            .withEmailSignIn()
            //.withAppleSignIn() // Apple sign in costs money
            .withGoogleSignIn()
    }
    
    var body: some View {
        AuthPickerView {
            authenticatedContent
        }
        .environment(authService)
    }
    
    var authenticatedContent: some View {
        NavigationStack {
            Group {
                if authService.authenticationState == .authenticated {
                    MainTabView()
                } else {
                    ZStack {
                        WelcomeBackground()
                        
                        VStack(spacing: 0) {
                            Spacer()
                            
                            Image("ShockTrack Transparent")
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 220)
                                .padding(.horizontal, 40)
                                .accessibilityLabel("ShockTrack")
                            
                            Text("ShockTrack")
                                .font(.system(size: 44, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(red: 0.05, green: 0.08, blue: 0.3))
                            
                            Text("Record. Analyze. Share.")
                                .font(.title3.weight(.medium))
                                .foregroundStyle(Color(red: 0.36, green: 0.42, blue: 0.56))
                                .padding(.top, 16)
                            
                            VStack(spacing: 16) {
                                Button {
                                    authService.isPresented = true
                                } label: {
                                    Text("Login")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 18)
                                        .foregroundStyle(.white)
                                        .background(Theme.brand, in: Capsule())
                                }
                                
                                Button {
                                    authService.isPresented = true
                                } label: {
                                    Text("Create Account")
                                        .font(.headline)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 18)
                                        .foregroundStyle(.primary)
                                        .overlay(Capsule().stroke(Theme.brand, lineWidth: 2))
                                }
                            }
                            .padding(.horizontal, 28)
                            .padding(.top, 36)
                            
                            Spacer()
                            Spacer().frame(height: 120)     // leaves room for the mountain artwork
                        }
                        
                    }
                }
            }
        }
        .onChange(of: authService.authenticationState) { _, newValue in
            // Automatically show auth UI when not authenticated
            if newValue != .authenticating {
                authService.isPresented = (newValue == .unauthenticated)
            }
        }
    }
}

struct WelcomeBackground: View {
    var body: some View {
        // TODO: replace with the real artwork once it's in Assets, e.g.
        Image("Login Wallpaper").resizable().scaledToFill().ignoresSafeArea()
        LinearGradient(
            colors: [.white, Theme.brand.opacity(0.15)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}
