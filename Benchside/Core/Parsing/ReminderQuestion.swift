/// "What are my reminders?" Whole phrases only, since "reminder" can be part of a note.
enum ReminderQuestion {
    static let request = ThingRequest(action: .find, name: "my reminders")

    private static let phrases: Set = [
        "what are my reminders", "what reminders do i have", "what reminders are set", "what reminders have i set",
        "do i have any reminders", "do i have reminders", "any reminders", "read my reminders", "read me my reminders",
        "read out my reminders", "list my reminders", "show me my reminders", "show my reminders", "my reminders",
        "what's on my reminders", "what is on my reminders", "tell me my reminders",
    ]

    static func parse(_ utterance: Utterance) -> ThingRequest? {
        phrases.contains(utterance.trimmed.map(\.word).joined(separator: " ")) ? request : nil
    }
}
