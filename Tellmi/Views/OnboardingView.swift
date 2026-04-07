//
//  OnboardingView.swift
//  OrganizationApp
//
//  Created by Merlin AI on 2026-03-12.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(\.dismiss) var dismiss
    @State private var currentPage = 0
    
    let pages = [
        OnboardingPage(
            icon: "wand.and.stars",
            title: "AI-Powered Widgets",
            description: "Just tell us what you want to track, and we'll create the perfect widget for you."
        ),
        OnboardingPage(
            icon: "square.grid.2x2.fill",
            title: "Your Personal Dashboard",
            description: "Customize your dashboard with widgets for habits, goals, progress, and more."
        ),
        OnboardingPage(
            icon: "chart.line.uptrend.xyaxis",
            title: "Track What Matters",
            description: "Stay motivated with visual progress tracking and insights."
        )
    ]
    
    var body: some View {
        VStack(spacing: 40) {
            // Skip button
            HStack {
                Spacer()
                Button("Skip") {
                    dismiss()
                }
                .padding()
            }
            
            // Page content
            TabView(selection: $currentPage) {
                ForEach(0..<pages.count, id: \.self) { index in
                    OnboardingPageView(page: pages[index])
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            
            // Continue button
            Button {
                if currentPage < pages.count - 1 {
                    withAnimation {
                        currentPage += 1
                    }
                } else {
                    dismiss()
                }
            } label: {
                Text(currentPage < pages.count - 1 ? "Continue" : "Get Started")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .cornerRadius(12)
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
    }
}

struct OnboardingPage {
    let icon: String
    let title: String
    let description: String
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: page.icon)
                .font(.system(size: 80))
                .foregroundStyle(.blue)
            
            VStack(spacing: 12) {
                Text(page.title)
                    .font(.title)
                    .fontWeight(.bold)
                
                Text(page.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .padding()
    }
}

#Preview {
    OnboardingView()
}
