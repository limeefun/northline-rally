# Russian co-driver recordings

The twelve mono WAV files in this folder were generated using [Piper TTS](https://github.com/OHF-Voice/piper1-gpl) 1.9.2 and the [ru_RU-dmitri-medium voice](https://huggingface.co/rhasspy/piper-voices/tree/main/ru/ru_RU/dmitri/medium). The [voice collection](https://huggingface.co/rhasspy/piper-voices) is MIT licensed. The Russian training dataset is CC0, as stated in the [voice model card](https://huggingface.co/rhasspy/piper-voices/blob/main/ru/ru_RU/dmitri/medium/MODEL_CARD).

The model runs at 22,050 Hz. Each recording contains the spoken direction and severity, using `Левый` for left, `Правый` for right, and `один`, `два`, `три`, `четыре`, `пять`, `шесть` for levels 1–6. The recordings were generated with length scale 0.83, noise scale 0.5 and noise-w scale 0.333. For example, from this folder with Piper and the model installed:

```sh
printf 'Левый один.\n' | python -m piper --model /path/to/ru_RU-dmitri-medium.onnx --length-scale 0.83 --noise-scale 0.5 --noise-w-scale 0.333 --output-file left_1.wav
```

To reduce the call latency, the recordings were trimmed to 45 ms before the first 10 ms window above 0.002 RMS and 100 ms after the last such window. A 5 ms half-cosine fade was applied at both edges.

The game bundles the recordings, so players can hear them offline on all supported platforms without installing Piper or downloading a model.
