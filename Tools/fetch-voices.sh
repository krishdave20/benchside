#!/bin/sh
# Puts Erlen's voices in Benchside/Resources/NaturalVoice: the Kokoro-82M model (Apache-2.0) and
# six voices, about 89 MB. They are too large for git. Run it once per checkout, along with
# Benchside/Core/SpeechRuntime/fetch-runtime.sh. Without them the app uses the voices of the phone.
set -eu

revision=1939ad2a8e416c0acfeecc08a694d14ef25f2231
base="https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/$revision"
here=$(cd "$(dirname "$0")/.." && pwd)/Benchside/Resources/NaturalVoice
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

while read -r sha256 path; do
    name=$(basename "$path")
    curl -fL --retry 3 -o "$work/$name" "$base/$path"
    echo "$sha256  $work/$name" | shasum -a 256 -c -
done <<LIST
04c658aec1b6008857c2ad10f8c589d4180d0ec427e7e6118ceb487e215c3cd0 onnx/model_q8f16.onnx
77a02c8e164413299b4b4c403b14f8e0e1c1b727db4d46a09d6327b861060a34 tokenizer.json
d583ccff3cdca2f7fae535cb998ac07e9fcb90f09737b9a41fa2734ec44a8f0b voices/af_heart.bin
f69d836209b78eb8c66e75e3cda491e26ea838a3674257e9d4e5703cbaf55c8b voices/af_bella.bin
fcf73c989033e9233e0b98713eca600c8c74dcc1614b37009d5450ff4a2274a0 voices/am_puck.bin
c27989f741f7ee34d273a39d8a595cc0837d35f5ced9a29b7cc162614616df43 voices/am_fenrir.bin
669fe0647f9dd04fcab92f1439a40eeb4c8b4ab1f82e4996fe3d918ce4a63b73 voices/bf_emma.bin
c4b235a4c1f2cd3b939fed08b899ce9385638b763f7b73a59616c4fc9bd6c9bc voices/bm_george.bin
LIST
cp "$work"/* "$here/"
echo "Installed the voices."
