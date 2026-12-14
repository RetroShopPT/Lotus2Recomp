/* MG-02: isolated Lotus II reference worker; one guest per process. */
#define _POSIX_C_SOURCE 200809L
#include "../preview/lotus_preview.h"
#include <inttypes.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

enum { PCM_CAP = 16384 };
static uint8_t rgba[LOTUS_RGBA_BYTES];
static int16_t pcm[PCM_CAP * 2];

static int error(FILE *out, const char *code, int detail) {
    fprintf(out, "ERR %s %d\n", code, detail);
    fflush(out);
    return 1;
}

int main(int argc, char **argv) {
    /* Keep core diagnostic printf() separate from framed stdout. */
    int wire = dup(STDOUT_FILENO);
    if (wire < 0 || dup2(STDERR_FILENO, STDOUT_FILENO) < 0) return 2;
    FILE *out = fdopen(wire, "wb");
    if (!out) return 2;
    if (argc != 3 || (strcmp(argv[1], "--pal") && strcmp(argv[1], "--ntsc")))
        return error(out, "ARG", 0);
    if (!lotus_preview_set_ntsc(!strcmp(argv[1], "--ntsc")))
        return error(out, "TIMING", 0);
    int rc = lotus_preview_open(argv[2]);
    if (rc) return error(out, "OPEN", rc);
    if (!lotus_preview_audio_enable()) return error(out, "AUDIO", 0);
    if (fprintf(out, "READY 1 %u %u 48000\n", LOTUS_WIDTH, LOTUS_HEIGHT) < 0 || fflush(out)) return 2;
    char line[128];
    while (fgets(line, sizeof line, stdin)) {
        if (!strchr(line, '\n')) return error(out, "COMMAND", 1);
        if (!strcmp(line, "QUIT\n")) {
            if (fputs("BYE\n", out) == EOF || fflush(out)) return 2;
            return fclose(out) ? 2 : 0;
        }
        unsigned p1, p2, frames;
        char extra;
        /* Bound all numeric inputs; reject suffixes and invalid frame counts. */
        if (strncmp(line, "STEP ", 5) ||
            sscanf(line + 5, "%3u %3u %3u %c", &p1, &p2, &frames, &extra) != 3 ||
            p1 > 31 || p2 > 31 || frames < 1 || frames > 8)
            return error(out, "COMMAND", 2);
        rc = lotus_preview_step(p1, p2, frames);
        if (rc < 0) return error(out, "GUEST", rc);
        LotusPreviewStatus s;
        lotus_preview_status(&s);
        size_t pixels = s.valid_image && lotus_preview_copy_rgba(rgba, sizeof rgba) ? sizeof rgba : 0;
        size_t samples = lotus_preview_audio_drain(pcm, PCM_CAP);
        /* ARM64 macOS and the portable test host are little-endian. */
        if (fprintf(out, "FRAME %d %" PRIu64 " %" PRIu64 " %" PRIu64 " %zu %zu\n",
                    rc, s.frame, s.steps, s.cycles, pixels, samples) < 0 ||
            fwrite(rgba, 1, pixels, out) != pixels ||
            fwrite(pcm, sizeof(int16_t)*2, samples, out) != samples ||
            fflush(out)) return 2;
    }
    return ferror(stdin) ? 2 : 0;
}
