# Sources for the reference book

Checked on 23 December 2026 by reading web pages. No dataset, book or archive was downloaded. A size
marked "measured" is what the server reports for the file. A size marked "estimate" is a guess at what
is left after trimming, and nobody has done the trimming yet.

Only sources that allow use in a commercial app, and do not make the app itself share alike, are
recommended. A public domain or CC BY source can go in a free App Store app and in a paid one.

## Recommended

| Source | Covers | License | Credit it needs | In the app | Quality |
|---|---|---|---|---|---|
| [IUPAC CIAAW, atomic weights 2024](https://www.ciaaw.org/abridged-atomic-weights.htm) | 118 elements, 84 with a weight | None stated. The page says © CIAAW. Only the numbers are used, with a citation. | Name and year | 10 KB, in the file now | The official table |
| [NIST SP 330](https://www.nist.gov/pml/special-publication-330) | SI constants, units, prefixes | [NIST public information](https://www.nist.gov/copyrights-disclaimers), may be copied | Name NIST | 5 KB, in the file now | Official. Table 7 misprints one prefix, so that one is left out. |
| [PubChem](https://pubchem.ncbi.nlm.nih.gov/) | Formula and molar mass, one record at a time | [NCBI places no restrictions](https://www.ncbi.nlm.nih.gov/home/about/policies/) on use. Whoever sent in a record may claim rights. | Ask: name NLM. The app shows the record number. | 8 KB, in the file now | Good for formulas. Names come from many senders. |
| [ChEBI](https://www.ebi.ac.uk/chebi/) | Names, synonyms, formulas, masses, short definitions | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), stated on the [About page](https://ebi.ac.uk/chebi/about) | Name ChEBI, link the license, say it was trimmed | About 1 MB for a few thousand chemicals (estimate) | Checked by curators. Best on biological chemicals, thinner on plain salts and buffers. |
| [NHGRI genetics glossary](https://www.genome.gov/genetics-glossary) | Nearly 250 genetics terms, a short paragraph each | [Public domain](https://www.genome.gov/about-nhgri/Policies-Guidance/Copyright) unless a credit line says otherwise | "Courtesy: National Human Genome Research Institute", with a link | About 150 KB, text only (estimate) | Clear, written for the public. Genetics only. |
| [MedlinePlus, Help Me Understand Genetics](https://medlineplus.gov/genetics/understanding/) | Short explanations. Take only "Cells and DNA" and "How Genes Work". | [Public domain](https://medlineplus.gov/about/using/usingcontent/) for the text. Pictures are not. | "Source: MedlinePlus, National Library of Medicine" | About 100 KB (estimate) | Good plain explanations. The other nine topics are about health, which Erlen stays out of. |

A second step, if the glossary turns out too thin:

| Source | Covers | License | Credit it needs | In the app | Quality |
|---|---|---|---|---|---|
| [NCI Thesaurus](https://evs.nci.nih.gov/thesaurus-downloads) | Definitions, synonyms and abbreviations in biomedicine | [CC BY 4.0](https://evs.nci.nih.gov/ftp1/NCI_Thesaurus/ThesaurusTermsofUse.htm). A changed copy may not use the name. | Name NCI, link the license, say it was trimmed | About 500 KB for a picked list (estimate) | Careful but dry. Mostly clinical, so every term has to be picked by hand. |
| [SI Brochure, BIPM](https://www.bipm.org/en/si-brochure) | Units and how to write them | CC BY 4.0 on the brochure's page. One PDF seems to say CC BY 3.0 IGO. Both allow this use. | Name BIPM, link the license | Under 50 KB (estimate) | The official text. NIST SP 330 covers most of it. |

## What is still missing

- **General chemistry and physics explained.** No textbook cleared the rules. See below.
- **Lab abbreviations.** No open list of them turned up. The lexicon, ChEBI synonyms and NCI Thesaurus
  each cover part. Until there is a source, "PBS" gets no meaning in the book.

## Left out

| Source | Why |
|---|---|
| [OpenStax Chemistry 2e](https://openstax.org/books/chemistry-2e/pages/preface), [Biology 2e](https://openstax.org/books/biology-2e/pages/preface), [Microbiology](https://openstax.org/books/microbiology/pages/preface) | Now CC BY-NC-SA 4.0: no commercial use, and share alike. OpenStax also asks for permission before any use in AI products. Copies from when they were CC BY are still around, but that makes the terms unclear. |
| [Concepts of Biology, 1st Canadian Edition](https://opentextbc.ca/biology/) | Listed as CC BY 4.0 in search results, but the site refused to be read, so neither the license nor the size could be confirmed. It is based on an OpenStax book. The best textbook candidate if someone opens the page and checks. |
| Introductory Chemistry, 1st Canadian Edition | CC BY-NC-SA 4.0 in search results |
| [IUPAC Gold Book](https://goldbook.iupac.org/) | Share alike in search results, and one record says no commercial use. The site refused to be read. |
| Wikipedia, Wiktionary | Share alike |
| [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing) | CC0, so the license is fine. Anyone can edit it, many chemicals are listed twice, and few facts name a source that could be shown. |
| [NIST constants database, SRD 121](https://physics.nist.gov/cuu/Constants/index.html) and other NIST Standard Reference Data | [Copyrighted, all rights reserved](https://www.nist.gov/srd/public-law). SP 330 has the constants the app needs. |
| [MeSH](https://www.nlm.nih.gov/databases/download/terms_and_conditions_mesh.html) | Allowed with credit, but the app would have to keep it current or say which year it has. The file size could not be read. |
| MedlinePlus condition pages (`ghr-summaries.xml`, 8.1 MB measured) | Public domain, but they are about diseases |
| PubChem bulk files | `CID-Title.gz` is 1.7 GB and `CID-Synonym-filtered.gz` is 1.0 GB, for names nobody has checked |

## Downloads that need a yes

Nothing here has been downloaded.

| File | Address | Size |
|---|---|---|
| ChEBI compounds | `https://ftp.ebi.ac.uk/pub/databases/chebi/flat_files/compounds.tsv.gz` | 7,107,745 bytes, measured |
| ChEBI names | `https://ftp.ebi.ac.uk/pub/databases/chebi/flat_files/names.tsv.gz` | 9,788,508 bytes, measured |
| ChEBI formulas and masses | `https://ftp.ebi.ac.uk/pub/databases/chebi/flat_files/chemical_data.tsv.gz` | 3,756,859 bytes, measured |
| NHGRI glossary text | `https://www.genome.gov/genetics-glossary` and the page of each term | No single file. Under 1 MB of text (estimate). |
| MedlinePlus, two topics | "Cells and DNA" and "How Genes Work", from `https://medlineplus.gov/genetics/understanding/` | No single file. Under 1 MB of text (estimate). |
| Later: NCI Thesaurus | `https://evs.nci.nih.gov/ftp1/NCI_Thesaurus/Thesaurus.FLAT.zip` | 17,226,208 bytes, measured |

The first three come to 20.7 MB on the Mac. They are trimmed there, and only the trimmed list goes in
the app. The list should be picked by what a teaching or research bench uses, not taken whole.

## How the file in the app was made

`Benchside/Resources/Reference/reference.json` was typed from pages read on 23 December 2026.

- **Atomic weights** come from the abridged CIAAW table for 2024. They were checked by a script against
  the full table on a second CIAAW page: every weight agrees within its uncertainty.
- **Elements with a range.** Fourteen elements vary in nature and have an interval in the full table.
  The abridged table gives one value for each, which is what the app uses. It is what
  others call the conventional value. The CIAAW page does not use that word. The app says so when a sum
  uses one, and shows the interval on the element's own page.
- **Formulas** come from PubChem. For each weight in the lexicon the record it cites was looked up, plus
  15 other common records. PubChem prints atoms in alphabetical order, so "ClNa" is written "NaCl" in
  the file. Both are kept, and the file does not load unless they have the same atoms.
- **Constants and prefixes** come from NIST SP 330. The prefix for 10⁻³⁰ is misprinted there, so it is
  left out.
