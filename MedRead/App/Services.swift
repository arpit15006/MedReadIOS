//
//  Services.swift
//  MedRead
//
//  Composition root for stateless core services, injected via the environment.
//  Holds the interpretation engine and the knowledge provider behind their
//  abstractions so they can be swapped (e.g. a licensed dataset) in one place.
//

import Foundation
import Observation

@MainActor
@Observable
final class Services {
    let engine: InterpretationEngine
    let knowledge: KnowledgeProvider
    let recognizer = TextRecognizer()

    init(
        engine: InterpretationEngine = InterpretationEngine(dictionary: BundledBrandDictionary()),
        knowledge: KnowledgeProvider = BundledKnowledgeProvider()
    ) {
        self.engine = engine
        self.knowledge = knowledge
    }
}
