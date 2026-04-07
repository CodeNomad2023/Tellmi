//
//  ContentView.swift
//  Tellmi
//
//  TEMPORARY PLACEHOLDER - Will be replaced with MainView.swift in Phase 3
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Text("Tellmi")
                .font(.largeTitle)
                .bold()
            
            Text("Architecture migration in progress...")
                .foregroundColor(.secondary)
            
            Text("Widget system → Unified Panel system")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
