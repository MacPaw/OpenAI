//
//  ContentView.swift
//  Demo
//
//  Created by Sihao Lu on 4/7/23.
//

import DemoChat
import OpenAI
import SwiftUI

struct ContentView: View {
    @ObservedObject var chatStore: ChatStore
    @ObservedObject var imageStore: ImageStore
    @ObservedObject var assistantStore: AssistantStore
    @ObservedObject var miscStore: MiscStore
    @ObservedObject var responsesStore: ResponsesStore
    @ObservedObject var filesStore: FilesStore
    @ObservedObject var mcpToolsStore: MCPToolsStore
    @Binding var isShowingAPIConfigModal: Bool
    
    @State private var selectedTab = 0
    @Environment(\.apiProvider) private var apiProvider

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatView(
                store: chatStore,
                assistantStore: assistantStore
            )
            .tabItem {
                Label("Chats", systemImage: "message")
            }
            .tag(0)

            Group {
                if apiProvider == .openAI {
                    ResponsesChatDetailView(store: responsesStore)
                } else {
                    OpenAIOnlyView(feature: "Responses", provider: apiProvider)
                }
            }.tabItem {
                Label("Responses", systemImage: "message.circle")
            }.tag(1)

            ImageView(
                store: imageStore
            )
            .tabItem {
                Label("Image", systemImage: "photo")
            }
            .tag(2)

            MCPToolsView(mcpStore: mcpToolsStore)
            .tabItem {
                Label("Github MCP", systemImage: "wrench.and.screwdriver")
            }
            .tag(3)

            MiscView(
                store: miscStore,
                chatStore: chatStore,
                assistantStore: assistantStore,
                filesStore: filesStore,
                isShowingAPIConfigModal: $isShowingAPIConfigModal
            )
            .tabItem {
                Label("Misc", systemImage: "ellipsis")
            }
            .tag(4)
        }
    }
}
