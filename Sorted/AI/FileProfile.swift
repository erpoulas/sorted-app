import FoundationModels

/// What the AI says about one file. Each description below tells the model how to fill in that answer.
@Generable
struct FileProfile: Codable, Sendable {
    @Guide(description: "One sentence saying what the file is")
    var summary: String
    @Guide(description: "Broad category, such as School, Work, Finance, Home, Health, Travel, Events, Recipes, Photos, Art, 3D Models, Music, Video, Software")
    var category: String
    @Guide(description: "For School, the matching class copied exactly from the list, if there is a list. Otherwise a short, reusable topic")
    var subcategory: String?
    @Guide(description: "A clear new file name of two to six words, based on what is inside, such as Biology Lab Report or Lisbon Packing List. No extension")
    var suggestedName: String
    @Guide(description: "The date written in the file as YYYY-MM-DD, if there is one")
    var detectedDate: String?
    @Guide(description: "Whether it's clear what this file is")
    var isClear: Bool
    @Guide(description: "0.9 if the contents clearly show what the file is, 0.7 if only the name does, 0.2 if neither does", .range(0...1))
    var confidence: Double
}
