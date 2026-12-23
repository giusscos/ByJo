//
//  SavesWhenClosed.swift
//  ByJo
//

import SwiftData
import SwiftUI

extension View {
    /// Writes changes to disk as soon as an editor closes. SwiftData's own autosave waits,
    /// so a crash or force quit right after saving would lose what was just entered.
    func savesWhenClosed() -> some View {
        modifier(SavesWhenClosed())
    }
}

private struct SavesWhenClosed: ViewModifier {
    @Environment(\.modelContext) private var modelContext

    func body(content: Content) -> some View {
        content.onDisappear {
            guard modelContext.hasChanges else { return }
            do {
                try modelContext.save()
            } catch {
                print("[SwiftData] save failed: \(error)")
            }
        }
    }
}
