//
//  PersistenceController.swift
//  MedRead
//
//  Builds the shared SwiftData ModelContainer. Stored locally only.
//

import Foundation
import SwiftData

enum PersistenceController {
    static let schema = Schema([
        Profile.self,
        Medicine.self,
        Reminder.self,
    ])

    /// The on-disk container used by the running app.
    @MainActor
    static func makeContainer() -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            ensurePrimaryProfile(in: container.mainContext)
            return container
        } catch {
            // A corrupt local store should not hard-crash the app on launch for
            // our non-technical users; fall back to an in-memory store so the
            // app remains usable (cabinet won't persist this session).
            let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            // swiftlint:disable:next force_try
            return try! ModelContainer(for: schema, configurations: [fallback])
        }
    }

    /// In-memory container for previews and tests.
    @MainActor
    static func makePreviewContainer() -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        // swiftlint:disable:next force_try
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        ensurePrimaryProfile(in: container.mainContext)
        return container
    }

    /// Guarantees a single primary profile exists.
    @MainActor
    static func ensurePrimaryProfile(in context: ModelContext) {
        let descriptor = FetchDescriptor<Profile>(predicate: #Predicate { $0.isPrimary == true })
        let existing = (try? context.fetch(descriptor)) ?? []
        if existing.isEmpty {
            context.insert(Profile(name: "Me", isPrimary: true))
            try? context.save()
        }
    }
}
