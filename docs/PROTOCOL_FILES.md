# Protocol files

Erlen imports and exports protocols as plain JSON text, in UTF-8. One file holds one
protocol. You can write one in any text editor. The app names its files `.erlenprotocol`, and also
opens the same text under another ending.

This is format version 2. Version 2 added the `why` of a step. Version 1 files still open.

## Example

The names and numbers are placeholders. This is not a real protocol.

```json
{
  "format": "erlen-protocol",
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
```

## Fields

| Field | Needed | Value |
|---|---|---|
| `format` | yes | Always `erlen-protocol` |
| `formatVersion` | yes | `1`, or `2` if any step has a `why` |
| `name` | yes | Text |
| `notes` | no | Text |
| `materials` | no | List of materials |
| `steps` | yes | List of steps, in order. It can be empty. |

A material has a `name`, and can have an `amount`, a `concentration` and `notes`.

A step has a `name`, and can have `notes`, a `why`, a `timer`, a `temperature` and a centrifuge
`speed`. The `why` is text: the reason for the step. An older Erlen can't read it, so a file with one says
version 2, and the older app then says that the file is too new.
What to get ready for a step is not in the file. The app finds it again from the step itself, so
marks that a person changed stay on their phone.

A timer is either one time, such as `"5 min"`, or a list of `stages` for a program with
several parts. Each stage has:

- `repeats`: how many times to run its steps, as a whole number from 1
- `steps`: each has a `time`, and can have a `name` and a `temperature`

The `time` is a quantity, or `"hold"` to wait until someone moves on. It cannot be left out.

## Starters

A starter is a protocol that comes with the app. Its file ends in `.starter.json`, sits in
`Benchside/Resources/Starters`, and has three more fields. All three are needed.

| Field | Value |
|---|---|
| `source` | Text. Where the protocol comes from. It is shown with the protocol. |
| `version` | A whole number from 1. Raise it with each change to the file. |
| `fields` | List of the fields it is for: `microbiology`, `cellCulture`, `molecularBiology`, `proteinBiochemistry`, `chemistry`, `microscopyHistology`, `plantBiology`, `teachingLab` |

A starter needs at least one step. Keep the file name once it has shipped, because copies point
back to it. A file that breaks a rule is left out of the app, and a test fails on it.

These fields are not allowed in other protocol files.

## Quantities

A quantity is a number, a space and a unit, in quotes: `"5 mL"`. Use a point for decimals.
`"2.5e-3 g"` also works. Amounts, concentrations and times must be more than zero.

| For | Units |
|---|---|
| `time`, `timer` | s, min, h, d |
| `temperature` | °C |
| `speed` | rpm, × g |
| `amount` | L, mL, µL, nL, kg, g, mg, µg, ng, pg, mol, mmol, µmol, nmol, pmol, fmol, U |
| `concentration` | M, mM, µM, nM, pM, g/L, mg/mL, µg/µL, µg/mL, ng/µL, ng/mL, X, % w/v, % v/v, U/µL, U/mL, cells/mL, OD600 |

Capitals matter. You can type `u` for `µ`, and a small `l` for liters, as in `ul`. `x g` works
for `× g`. Erlen never turns rpm into × g, since that depends on the rotor.

Erlen does not guess units. `"5"`, `"5 m"` and `"5 %"` are errors, because each could
mean more than one thing.

## Errors

If anything is wrong, nothing is imported. The error gives the place and the reason, such as
step 2, timer: no unit. Places count from 1.

These are also errors:

- a field Erlen does not know, since it may be a spelling mistake
- the same field twice in one object
- a file from a later format version

## Importing and exporting

An imported protocol is always a new one, at version 1. It never replaces a saved protocol.
Export leaves out the version number and the history of past runs.

The numbers in a file are read as written. Erlen does not check that they are right for
your experiment.
