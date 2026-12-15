/*
 * midi2wav.c — TinySoundFont + TinyMidiLoader MIDI-to-WAV renderer for Bellwater.
 * Compile: gcc -O2 -o tools/audio/midi2wav tools/audio/midi2wav.c -lm
 * Usage:   ./tools/audio/midi2wav <soundfont.sf2> <input.mid> <output.wav> [tail_seconds]
 */
#define TSF_IMPLEMENTATION
#include "tsf.h"
#define TML_IMPLEMENTATION
#include "tml.h"

#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <math.h>

static void write_u16_le(FILE *f, uint16_t v) {
    uint8_t b[2] = { (uint8_t)(v & 0xFF), (uint8_t)((v >> 8) & 0xFF) };
    fwrite(b, 1, 2, f);
}

static void write_u32_le(FILE *f, uint32_t v) {
    uint8_t b[4] = {
        (uint8_t)(v & 0xFF),
        (uint8_t)((v >> 8) & 0xFF),
        (uint8_t)((v >> 16) & 0xFF),
        (uint8_t)((v >> 24) & 0xFF)
    };
    fwrite(b, 1, 4, f);
}

int main(int argc, char **argv) {
    if (argc < 4) {
        fprintf(stderr, "Usage: %s <sf2> <mid> <wav> [tail_sec]\n", argv[0]);
        return 1;
    }
    const char *sf2_path = argv[1];
    const char *mid_path = argv[2];
    const char *wav_path = argv[3];
    double tail_sec = (argc >= 5) ? atof(argv[4]) : 1.5;

    tsf *synth = tsf_load_filename(sf2_path);
    if (!synth) {
        fprintf(stderr, "Failed to load SoundFont: %s\n", sf2_path);
        return 2;
    }

    tml_message *midi = tml_load_filename(mid_path);
    if (!midi) {
        fprintf(stderr, "Failed to load MIDI: %s\n", mid_path);
        tsf_close(synth);
        return 3;
    }

    const int sample_rate = 44100;
    const int channels = 2;
    tsf_channel_set_bank_preset(synth, 9, 128, 0); /* GM percussion on ch 9 */
    tsf_set_output(synth, TSF_STEREO_INTERLEAVED, sample_rate, -3.0f);
    tsf_set_max_voices(synth, 128);

    unsigned int total_ms = 0;
    tml_get_info(midi, NULL, NULL, NULL, NULL, &total_ms);
    double total_sec = (total_ms / 1000.0) + tail_sec;
    size_t total_frames = (size_t)(total_sec * sample_rate);
    if (total_frames < (size_t)sample_rate) total_frames = (size_t)sample_rate;

    float *fbuf = (float *)calloc(total_frames * channels, sizeof(float));
    if (!fbuf) {
        fprintf(stderr, "Out of memory allocating %.2f MB\n", (total_frames * channels * 4.0) / (1024.0 * 1024.0));
        tml_free(midi);
        tsf_close(synth);
        return 4;
    }

    tml_message *msg = midi;
    const int block_frames = 256;
    double msec = 0.0;
    size_t frame_pos = 0;

    while (frame_pos < total_frames) {
        int chunk = block_frames;
        if (frame_pos + (size_t)chunk > total_frames) {
            chunk = (int)(total_frames - frame_pos);
        }
        msec += (chunk * 1000.0) / sample_rate;

        for (; msg && msg->time <= msec; msg = msg->next) {
            switch (msg->type) {
                case TML_PROGRAM_CHANGE:
                    tsf_channel_set_presetnumber(synth, msg->channel, msg->program, (msg->channel == 9));
                    break;
                case TML_NOTE_ON:
                    if (msg->velocity > 0)
                        tsf_channel_note_on(synth, msg->channel, msg->key, msg->velocity / 127.0f);
                    else
                        tsf_channel_note_off(synth, msg->channel, msg->key);
                    break;
                case TML_NOTE_OFF:
                    tsf_channel_note_off(synth, msg->channel, msg->key);
                    break;
                case TML_PITCH_BEND:
                    tsf_channel_set_pitchwheel(synth, msg->channel, msg->pitch_bend);
                    break;
                case TML_CONTROL_CHANGE:
                    tsf_channel_midi_control(synth, msg->channel, msg->control, msg->control_value);
                    break;
                default:
                    break;
            }
        }

        tsf_render_float(synth, fbuf + frame_pos * channels, chunk, 0);
        frame_pos += (size_t)chunk;
    }

    /* Soft peak normalize to -1.5 dBFS to preserve dynamics while preventing clipping */
    float peak = 0.0001f;
    for (size_t i = 0; i < total_frames * channels; i++) {
        float a = fabsf(fbuf[i]);
        if (a > peak) peak = a;
    }
    float gain = (peak > 0.84f) ? (0.84f / peak) : 1.0f;

    int16_t *pcm = (int16_t *)malloc(total_frames * channels * sizeof(int16_t));
    if (!pcm) {
        free(fbuf);
        tml_free(midi);
        tsf_close(synth);
        return 5;
    }
    for (size_t i = 0; i < total_frames * channels; i++) {
        float s = fbuf[i] * gain;
        if (s > 1.0f) s = 1.0f;
        if (s < -1.0f) s = -1.0f;
        pcm[i] = (int16_t)(s * 32767.0f);
    }

    FILE *out = fopen(wav_path, "wb");
    if (!out) {
        fprintf(stderr, "Failed to open output WAV: %s\n", wav_path);
        free(pcm);
        free(fbuf);
        tml_free(midi);
        tsf_close(synth);
        return 6;
    }

    uint32_t data_bytes = (uint32_t)(total_frames * channels * sizeof(int16_t));
    fwrite("RIFF", 1, 4, out);
    write_u32_le(out, 36 + data_bytes);
    fwrite("WAVE", 1, 4, out);
    fwrite("fmt ", 1, 4, out);
    write_u32_le(out, 16);
    write_u16_le(out, 1); /* PCM */
    write_u16_le(out, channels);
    write_u32_le(out, sample_rate);
    write_u32_le(out, sample_rate * channels * 2);
    write_u16_le(out, channels * 2);
    write_u16_le(out, 16);
    fwrite("data", 1, 4, out);
    write_u32_le(out, data_bytes);
    fwrite(pcm, 1, data_bytes, out);
    fclose(out);

    free(pcm);
    free(fbuf);
    tml_free(midi);
    tsf_close(synth);
    return 0;
}
