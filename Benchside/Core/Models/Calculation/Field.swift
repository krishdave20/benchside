/// The name of an input or result. Errors, warnings and the session log all use it. The UI
/// turns it into words, so that text stays in the string files.
enum Field: String, Codable, Sendable, CaseIterable {
    // Solutions
    case stockConcentration, targetConcentration, finalConcentration, concentration
    case stockVolume, diluentVolume, finalVolume, volume
    case mass, amount, molarMass, percent, liquidVolume
    // Series, mixes and recipes
    case startConcentration, dilutionFactor, wellCount, replicates, volumePerWell
    case transferVolume, totalStock, totalDiluent, volumeLeftPerWell, plateFormat
    case components, componentVolume, componentMass, reactions, overage
    case mixPerTube, totalMix, addedPerTube, recipeVolume
    // Centrifuge and optical density
    case speed, force, rotorRadius
    case opticalDensity, targetOpticalDensity, cellsPerOD, cellDensity
    case firstReading, secondReading, elapsedTime, doublingTime, growthRate
    // Counting
    case liveCells, deadCells, totalCells, squaresCounted, volumePerSquare, cellsCounted
    case viability, colonies, volumePlated, colonyDensity, outgrowthVolume
    case transformationEfficiency
    // Cell culture
    case seedingDensity, growthArea, suspensionVolume, totalSuspension, mediumVolume, splitRatio
    // Nucleic acids and protein
    case a260, a280, a230, ratio260to280, ratio260to230, pathLength, absorbanceFactor
    case extinctionCoefficient, dnaMass, sequenceLength, moleculeType, copies
    case vectorMass, vectorLength, insertLength, insertMass, molarRatio
    case dnaConcentration, dnaVolume, bufferConcentration, bufferVolume, enzymes, enzymeActivity
    case enzymeVolume, waterVolume, totalVolume
    case sequence, strandConcentration, sodium, meltingTemperature
    case gcContent, reverseComplement
    // Bench tools
    case label, rows, columns, wells, wellsFilled, wellsPlanned, filledSoFar
    case rotorPlaces, tubes, tubePlaces, balanceTubes, balancePlaces
    case typedLine, answer, counted
}
