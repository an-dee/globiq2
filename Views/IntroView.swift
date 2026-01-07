//
//  IntroView.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI

struct IntroView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 24) {
                // Simple splash / intro
                Image(systemName: "globe.europe.africa.fill")
                    .font(.system(size: 72))
                    .foregroundColor(.white)
                
                Text("globiq")
                    .font(.largeTitle.weight(.bold))
                    .foregroundColor(.white)
                
                NavigationLink {
                    MainMenuView()
                } label: {
                    Text("Enter")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 24)
            }
        }
    }
}

