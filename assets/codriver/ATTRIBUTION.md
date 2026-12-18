# Radio co-driver recordings (English and Russian)

The game contains 40 original, synthetic pace calls, in `en` and `ru`. The 24 turn calls give the direction first, followed by the turn severity from one to six. The other 16 warn about jumps, dry dips, water-filled dips, steep uphill and downhill sections, puddles, and which side to pass a rock obstruction. They were generated using [Piper TTS](https://github.com/OHF-Voice/piper1-gpl) 1.9.2 with two single-speaker medium models from the MIT-licensed [Piper voices collection](https://huggingface.co/rhasspy/piper-voices).

- English: [`en_US-joe-medium`](https://huggingface.co/rhasspy/piper-voices/blob/main/en/en_US/joe/medium/MODEL_CARD), CC0 training dataset.
- Russian: [`ru_RU-dmitri-medium`](https://huggingface.co/rhasspy/piper-voices/blob/main/ru/ru_RU/dmitri/medium/MODEL_CARD), CC0 training dataset.

The English synthesis uses a phoneme length scale of 0.82 and the Russian synthesis uses 0.78. Noise scale is 0.48, phoneme-width noise scale is 0.28. For example, with Piper and the voice model installed:

```sh
printf 'Right six.\n' | python -m piper_tts --model /path/to/en_US-joe-medium.onnx --length-scale 0.82 --noise-scale 0.48 --noise-w-scale 0.28 --output-file right_6.wav
```

The radio sound is baked into every recording. The signal is high-passed at 260 Hz, low-passed at 3.9 kHz, lightly boosted around 1.8 kHz and compressed at a 3.5:1 ratio with a short attack and release. Soft saturation, a faint band-limited noise bed and edge fades add radio character. The processing was done before encoding, so the game does not need to run audio effects during driving.

The files use Ogg Vorbis, mono, 22,050 Hz, encoded with libvorbis 1.3.7 using a VBR quality value of 0.30 (`oggenc -q 3`). This conforms to [Godot's audio import guidance](https://docs.godotengine.org/en/4.5/tutorials/assets_pipeline/importing_audio_samples.html) for speech and to [Xiph's Vorbis guidance](https://xiph.org/vorbis/doc/vorbisenc/overview.html) favoring quality-controlled variable bitrate. The turn audio packet payload measures 38–48 kb/s (44 kb/s mean). The small separate files include substantial Ogg setup headers, so their total file bitrate is higher (77–98 kb/s). The 24 turn recordings total 177,356 bytes. Their decoded clip durations are 0.56–0.90 seconds with peak levels between −4.1 and −2.2 dBFS without clipped samples. The hazard calls use the same recording and processing settings and total 141,255 bytes, with decoded durations of 0.77–1.11 seconds and peaks between −4.0 and −3.2 dBFS without clipped samples.

| Hazard | English | Russian |
| --- | --- | --- |
| Jump | Caution, jump. | Осторожно, трамплин. |
| Dry dip | Caution, dip. | Осторожно, яма. |
| Water-filled dip | Water-filled dip. | Яма с водой. |
| Downhill | Steep downhill. | Крутой спуск. |
| Uphill | Steep uphill. | Крутой подъём. |
| Puddle | Caution, puddle. | Осторожно, лужа. |
| Rock obstruction | Rocks, keep left. / Rocks, keep right. | Камни, держись левее. / Камни, держись правее. |

The game bundles only the final Ogg recordings, so players can hear them offline without any speech model or network request.
