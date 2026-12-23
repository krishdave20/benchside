# Natural voice trial

Can a natural voice, Kokoro-82M, run well inside the app on an iPhone? The code is
`Benchside/Features/Voice/Natural`. Nothing in the app uses it yet. This page is how to measure
it on a phone.

## What you need

A folder named `voice-trial` with these files. None of them go in the repository.

| File | Size | From |
| --- | --- | --- |
| `model_q8f16.onnx` | 86 MB | `onnx/` in the model repository |
| `model_fp16.onnx` | 163 MB | `onnx/` in the model repository |
| `tokenizer.json` | 3 KB | the model repository |
| `af_heart.bin` and any other voices | 0.5 MB each | `voices/` in the model repository |

The model repository is `onnx-community/Kokoro-82M-v1.0-ONNX` on Hugging Face, revision
`1939ad2a8e416c0acfeecc08a694d14ef25f2231`, Apache-2.0. One model is enough. The test measures
the ones it finds. It times `af_heart`, then tries every other voice in the folder once.

## Steps

The test runs inside the real app, so the app on the phone is replaced by this branch. Its data
stays, but a branch older than the installed app may not read newer data. Use a spare phone, or
export your data first.

1. Get ONNX Runtime, once per checkout, before opening Xcode:

   ```bash
   sh Benchside/Core/SpeechRuntime/fetch-runtime.sh
   ```

2. Connect the phone by cable, unlock it, and run the app on it once from Xcode, so the app has a
   Documents folder. Find the phone's identifier with `xcrun devicectl list devices` and put it
   in `PHONE`:

   ```bash
   PHONE=the-identifier
   ```

3. Copy the folder into the app's Documents:

   ```bash
   xcrun devicectl device copy to --device "$PHONE" \
     --domain-type appDataContainer --domain-identifier dev.benchside.Benchside \
     --source path/to/voice-trial --destination Documents/voice-trial
   ```

   Check that the files are directly in `Documents/voice-trial`, not one folder deeper:

   ```bash
   xcrun devicectl device info files --device "$PHONE" \
     --domain-type appDataContainer --domain-identifier dev.benchside.Benchside \
     | grep voice-trial
   ```

4. Charge the phone above 20%, turn off Low Power Mode, close other apps and keep the screen on.
   Then run only this test, because others running beside it would spoil the numbers. In Xcode,
   click the diamond next to `measureNaturalVoices` in `VoiceTrialTests.swift`. Or:

   ```bash
   xcodebuild test -project Benchside.xcodeproj -scheme Benchside \
     -destination "platform=iOS,id=$PHONE" -allowProvisioningUpdates \
     -only-testing:BenchsideTests/VoiceTrialTests
   ```

   Signing needs a team. Pick it in Xcode, or add `DEVELOPMENT_TEAM=` to the command. Do not
   commit it.

5. Read the numbers in the test log. The same lines are in a file on the phone:

   ```bash
   xcrun devicectl device copy from --device "$PHONE" \
     --domain-type appDataContainer --domain-identifier dev.benchside.Benchside \
     --source Documents/voice-trial/results.txt --destination results.txt
   ```

6. Empty the folder on the phone afterwards. It takes about 250 MB:

   ```bash
   mkdir empty
   xcrun devicectl device copy to --device "$PHONE" \
     --domain-type appDataContainer --domain-identifier dev.benchside.Benchside \
     --source empty --destination Documents/voice-trial --remove-existing-content true
   ```

If the test says "skipped", the reason is next to it: the package is missing, or the files are
not where step 3 puts them.

## Reading the numbers

- **Load** happens once, before the first line. The second model may load faster or slower than
  it would alone, so run each model by itself for a fair comparison.
- **First sound** is the wait after the model has loaded. The voice speaks sentence by sentence,
  so this is the time to make the first sentence. The speaker adds a little more.
- **Seconds of work per second of speech** must stay well under 1, or a long answer has gaps.
- **Voices tried** lists any voice whose sound came out broken. On a Mac the fp16 model does this
  for `am_fenrir` with some sentences.
- **Peak memory** counts against the app. iOS closes an app that goes over its limit, which
  depends on the phone.
- The first run is the one a user meets. The typical one is the middle of three.
