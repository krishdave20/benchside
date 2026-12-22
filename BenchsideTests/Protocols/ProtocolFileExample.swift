/// The example in docs/PROTOCOL_FILES.md. Change both together.
enum ProtocolFileExample {
    static let text = """
        {
          "format": "benchside-protocol",
          "formatVersion": 1,
          "name": "Example",
          "notes": "Not a real protocol.",
          "materials": [
            { "name": "Material A", "amount": "5 mL", "concentration": "10 X" }
          ],
          "steps": [
            { "name": "Step A", "timer": "5 min" },
            { "name": "Step B", "notes": "No timer." },
            {
              "name": "Step C",
              "timer": {
                "stages": [
                  {
                    "repeats": 3,
                    "steps": [
                      { "name": "Part 1", "temperature": "30 °C", "time": "30 s" },
                      { "name": "Part 2", "time": "1 min" }
                    ]
                  },
                  { "repeats": 1, "steps": [{ "temperature": "4 °C", "time": "hold" }] }
                ]
              }
            }
          ]
        }
        """
}
