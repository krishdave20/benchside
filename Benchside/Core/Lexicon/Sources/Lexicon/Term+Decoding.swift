// Reading terms from JSON. These are written by hand so that a contributor can leave out
// optional fields. The version Swift generates would reject a missing array.

extension Term: Decodable {
    private enum CodingKeys: String, CodingKey {
        case canonical, spokenVariants, category, toolkits, biasPhrases, priority
        case chemicalForms, definition
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            canonical: try values.decode(String.self, forKey: .canonical),
            spokenVariants: try values.decodeIfPresent([String].self, forKey: .spokenVariants) ?? [],
            category: try values.decode(Category.self, forKey: .category),
            toolkits: try values.decode(Set<Toolkit>.self, forKey: .toolkits),
            biasPhrases: try values.decodeIfPresent([String].self, forKey: .biasPhrases) ?? [],
            priority: try values.decodeIfPresent(Priority.self, forKey: .priority) ?? .normal,
            chemicalForms: try values.decodeIfPresent([ChemicalForm].self, forKey: .chemicalForms) ?? [],
            definition: try values.decodeIfPresent(Definition.self, forKey: .definition)
        )
    }
}

extension ChemicalForm: Decodable {
    private enum CodingKeys: String, CodingKey {
        case name, gramsPerMole, source
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            name: try values.decode(String.self, forKey: .name),
            molecularWeight: MolecularWeight(
                gramsPerMole: try values.decode(Double.self, forKey: .gramsPerMole)),
            source: try values.decode(String.self, forKey: .source)
        )
    }
}
