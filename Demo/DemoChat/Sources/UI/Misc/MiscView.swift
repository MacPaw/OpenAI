//
//  MiscView.swift
//  DemoChat
//
//  Created by Aled Samuel on 22/04/2023.
//

import SwiftUI

public struct MiscView: View {
    @ObservedObject var store: MiscStore
    @ObservedObject var chatStore: ChatStore
    @ObservedObject var assistantStore: AssistantStore
    @ObservedObject var filesStore: FilesStore
    @Binding var isShowingAPIConfigModal: Bool
    
    public init(
        store: MiscStore,
        chatStore: ChatStore,
        assistantStore: AssistantStore,
        filesStore: FilesStore,
        isShowingAPIConfigModal: Binding<Bool> = .constant(false)
    ) {
        self.store = store
        self.chatStore = chatStore
        self.assistantStore = assistantStore
        self.filesStore = filesStore
        self._isShowingAPIConfigModal = isShowingAPIConfigModal
    }
    
    public var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Configuration")) {
                    Button("API Configuration") {
                        isShowingAPIConfigModal = true
                    }
                }
                Section(header: Text("Models")) {
                    NavigationLink("List Models", destination: ListModelsView(store: store))
                    NavigationLink("Retrieve Model", destination: RetrieveModelView())
                }
                Section(header: Text("Assistants Beta")) {
                    NavigationLink("Assistants", destination: AssistantsView(
                        store: chatStore,
                        assistantStore: assistantStore
                    ))
                }
                Section(header: Text("Files")) {
                    NavigationLink("Files", destination: FilesView(store: filesStore))
                }
                Section(header: Text("Moderations")) {
                    NavigationLink("Moderation Chat", destination: ModerationChatView(store: store))
                }
                Section(header: Text("Audio")) {
                    NavigationLink("Create Speech", destination: TextToSpeechView(store: SpeechStore(openAIClient: store.openAIClient)))
                    NavigationLink("Transcribe", destination: TranscribeView(miscStore: store))
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Misc")
        }
    }
}

struct RetrieveModelView: View {
    var body: some View {
        Text("Retrieve Model: TBD")
            .font(.largeTitle)
    }
}
