//
//  ContentView.swift
//  liquiditylens
//
//  Created by patron on 2/13/26.
//

import SwiftUI

struct ContentView: View {
    @State private var hasEnteredApp = false

    var body: some View {
        Group {
            if hasEnteredApp {
                MainTabView()
            } else {
                splash
            }
        }
        .preferredColorScheme(.dark)
    }

    private var splash: some View {
        ZStack {
            LLTheme.backgroundGradient
                .ignoresSafeArea()

            VStack(spacing: 30) {
                Spacer()

                Image(systemName: "eyeglasses")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 80, height: 80)
                    .foregroundStyle(LLTheme.accent)

                Text("LiquidityLens")
                    .font(.custom("AvenirNext-DemiBold", size: 34))
                    .tracking(0.5)
                    .foregroundStyle(.white)

                Text("See your cash clearly.")
                    .font(.custom("AvenirNext-Medium", size: 18))
                    .foregroundStyle(LLTheme.muted)

                Spacer()

                Button {
                    hasEnteredApp = true
                } label: {
                    Text("Get Started")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.horizontal, 40)

                Spacer()
            }
        }
    }
}

#Preview("Splash") {
    ContentView()
}

#Preview("Main app") {
    MainTabView()
}
