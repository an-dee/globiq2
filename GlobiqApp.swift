//
//  GlobiqApp.swift
//  globiq
//
//  Created by Andreas Lidzba on 03.01.26.
//



import SwiftUI

@main
struct GlobiqApp: App {
    init() {
        print("GlobiqApp launched")
    }
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                IntroView()
            }
        }
    }
}

