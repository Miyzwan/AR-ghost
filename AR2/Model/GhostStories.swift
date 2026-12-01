//
//  GhostStories.swift
//  AR2
//

import Foundation

// Kalimat pembuka dan langkah khas tiap hantu. Kode gestur tiap hantu harus unik (dicek unit test).
extension GhostStory {
    static let misterQ = GhostStory(
        intro: "Sniff… your aura smells sour. Cheer up?",
        steps: [
            StoryStep(spot: .aboveHead, gesture: .smile),
            StoryStep(spot: .shoulder(.right), gesture: .nod),
            StoryStep(spot: .palm, gesture: .openPalm),
        ]
    )

    static let trueForm = GhostStory(
        intro: "WHO MADE MISTER Q SOFT?! Was it YOU?!",
        steps: [
            StoryStep(spot: .inFrontOfFace, gesture: .shakeHead),
            StoryStep(spot: .aboveHead, gesture: .punch),
            StoryStep(spot: .shoulder(.left), gesture: .cheekPuff),
        ]
    )

    static let boo = GhostStory(
        intro: "I'm clinging to you! Hug me?",
        steps: [
            StoryStep(spot: .chest, gesture: .touchGhost),
            StoryStep(spot: .besideHead(.left), gesture: .tiltHead),
            StoryStep(spot: .inFrontOfFace, gesture: .kiss),
        ]
    )

    static let wavy = GhostStory(
        intro: "Hello? HELLO? Can anybody see me?",
        steps: [
            StoryStep(spot: .aboveHead, gesture: .wave),
            StoryStep(spot: .palm, gesture: .peace),
            StoryStep(spot: .shoulder(.right), gesture: .wink),
        ]
    )

    static let mochi = GhostStory(
        intro: "Zzz… purrr… (Shh, don't wake her.)",
        steps: [
            StoryStep(spot: .aboveHead, gesture: .holdStill),
            StoryStep(spot: .palm, gesture: .pinch),
            StoryStep(spot: .shoulder(.left), gesture: .tongueOut),
        ]
    )

    static let nori = GhostStory(
        intro: "Hehe… hide and seek! You count first.",
        steps: [
            StoryStep(spot: .peekBehindHead, gesture: .hideFace),
            StoryStep(spot: .shoulder(.right), gesture: .fist),
            StoryStep(spot: .inFrontOfFace, gesture: .eyebrowRaise),
        ]
    )

    static let witch = GhostStory(
        intro: "Wheee! My broom can't steer! Which way?",
        steps: [
            StoryStep(spot: .aboveHead, gesture: .point),
            StoryStep(spot: .palm, gesture: .mouthOpen),
            StoryStep(spot: .besideHead(.right), gesture: .thumbsUp),
        ]
    )

    static let reaper = GhostStory(
        intro: "Good evening. Forgive the intrusion. Shall we greet?",
        steps: [
            StoryStep(spot: .inFrontOfFace, gesture: .nod),
            StoryStep(spot: .shoulder(.left), gesture: .holdStill),
            StoryStep(spot: .aboveHead, gesture: .point),
        ]
    )

    static let captain = GhostStory(
        intro: "ARRR! Land ho! Shout with me, matey!",
        steps: [
            StoryStep(spot: .aboveHead, gesture: .mouthOpen),
            StoryStep(spot: .shoulder(.right), gesture: .wink),
            StoryStep(spot: .palm, gesture: .fist),
        ]
    )

    static let pixel = GhostStory(
        intro: "INSERT COIN TO CONTINUE.",
        steps: [
            StoryStep(spot: .inFrontOfFace, gesture: .pinch),
            StoryStep(spot: .aboveHead, gesture: .thumbsUp),
            StoryStep(spot: .shoulder(.left), gesture: .punch),
        ]
    )
}
