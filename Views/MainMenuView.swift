
import SwiftUI

struct MainMenuView: View {
    var body: some View {
        List {
            Section {
                Text("globiq")
                    .font(.largeTitle.bold())
            }
            
            Section("Play") {
                NavigationLink {
                    SingleplayerView()
                } label: {
                    HStack {
                        Text("Singleplayer")
                        Spacer()
                        Image(systemName: "gamecontroller")
                            .foregroundColor(.blue)
                    }
                }
                
                NavigationLink {
                    MultiplayerMenuView()
                } label: {
                    HStack {
                        Text("Multiplayer")
                        Spacer()
                        Image(systemName: "person.3")
                            .foregroundColor(.green)
                    }
                }
            }
            
            Section("Settings Preview") {
                HStack {
                    Text("Round duration")
                    Spacer()
                    Text("2 minutes")
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle("Main Menu")
    }
}

